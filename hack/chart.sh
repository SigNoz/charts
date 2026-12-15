#!/bin/bash
# Adds the charts released by this run to docs/index.yaml and opens a pull
# request for it.
#
# The index is updated in a clean clone of the chart repository, not in the
# checkout the script runs from: the release job's checkout keeps the job's own
# token in its git config, and the clone starts from the current tip of the base
# branch, so the pull request never reverts an index change merged since the
# release started.
#
# Run from the root of this repository, where chart-releaser has left the
# packaged charts in .cr-release-packages. The script takes from them only which
# releases this run produced, <release>.tgz each, and indexes the files attached
# to those releases. Needs git, gh, cr and curl on PATH.
#
# Usage: hack/chart.sh
#
# Environment:
#   GITHUB_TOKEN  token allowed to push to CHARTS_REPO and open pull requests on
#                 it. Read from the environment rather than an argument so that
#                 it stays out of the process list.
#   GIT_USER      name recorded as the author of the index commit
#   GIT_EMAIL     email recorded as the author of the index commit
#   CHARTS_REPO   chart repository, defaults to SigNoz/charts
#   CHARTS_BASE   branch the index is read from and the pull request targets,
#                 defaults to main
#
# The branch, the commit and the pull request are named after the releases the
# index gains: release/index-signoz-1.0.3 and "chore(release): add signoz-1.0.3
# to the chart index". Several releases are joined in index order.
#
# Doing nothing is a success: the script exits 0 when the index already has the
# released charts. The push fails when the index branch for those releases is
# already on the remote, because a previous run got that far: delete the branch
# and rerun to redo it.

set -euo pipefail

readonly TOKEN="${GITHUB_TOKEN:?GITHUB_TOKEN is required}"
readonly AUTHOR="${GIT_USER:?GIT_USER is required}"
readonly EMAIL="${GIT_EMAIL:?GIT_EMAIL is required}"
readonly REPO="${CHARTS_REPO:-SigNoz/charts}"
readonly BASE="${CHARTS_BASE:-main}"

readonly PACKAGES="${PWD}/.cr-release-packages"

WORK="$(mktemp -d)"
readonly WORK
trap 'rm -rf "${WORK}"' EXIT

echo ">> Cloning ${REPO}"
# Anonymously, so that the token never reaches the fetch URL. It is needed for
# the push and for the pull request only.
git clone --quiet --depth 1 --branch "${BASE}" "https://github.com/${REPO}.git" "${WORK}"
git -C "${WORK}" remote set-url --push origin "https://x-access-token:${TOKEN}@github.com/${REPO}.git"

echo ">> Fetching the released charts"
# cr takes each entry's link from the release but its digest from the file it is
# given, and a chart packaged again is never byte-identical to the released one,
# so cr is given the files attached to the releases rather than this run's
# packages.
mkdir "${WORK}/.cr-release-packages"
for package in "${PACKAGES}"/*.tgz; do
  if [[ ! -f "${package}" ]]; then
    echo ">> No packaged charts in ${PACKAGES}" >&2
    exit 1
  fi
  release="$(basename "${package}" .tgz)"
  curl --fail --silent --show-error --location \
    --connect-timeout 10 --max-time 120 --retry 3 \
    --output "${WORK}/.cr-release-packages/${release}.tgz" \
    "https://github.com/${REPO}/releases/download/${release}/${release}.tgz"
done

echo ">> Updating the chart index"
# cr reads the index from origin/${BASE} of the repository it runs in, so it
# runs in the clone, whose origin/${BASE} is the commit the branch is cut from.
(
  cd "${WORK}"
  CR_TOKEN="${TOKEN}" cr index \
    --owner "${REPO%%/*}" \
    --git-repo "${REPO#*/}" \
    --package-path "${WORK}/.cr-release-packages" \
    --pages-branch "${BASE}" \
    --pages-index-path docs/index.yaml \
    --index-path "${WORK}/.cr-index/index.yaml"
)

# cr writes no index file when the index already has the releases.
if [[ ! -f "${WORK}/.cr-index/index.yaml" ]]; then
  echo ">> The chart index is already up to date, nothing to do"
  exit 0
fi
cp "${WORK}/.cr-index/index.yaml" "${WORK}/docs/index.yaml"

# Every chart cr adds links to its release, as
# https://github.com/<owner>/<repo>/releases/download/<release>/<chart>.tgz, so
# the links the change adds name the releases it adds, such as signoz-1.0.3.
# A chart chart-releaser packaged but skipped, because its release already
# exists, is in the index already and adds no link.
releases="$(git -C "${WORK}" diff -- docs/index.yaml |
  sed -n "s|^+ *- https://github\.com/${REPO}/releases/download/\([^/]*\)/[^/]*\.tgz$|\1|p" |
  awk '!seen[$0]++')"
if [[ -z "${releases}" ]]; then
  echo ">> cr updated the chart index but added no release link to it" >&2
  exit 1
fi
readonly BRANCH="release/index-${releases//$'\n'/-}"
readonly TITLE="chore(release): add ${releases//$'\n'/, } to the chart index"

body="#### Chores"$'\n'
while read -r release; do
  body+=$'\n'"- Add \`${release}\` to the chart index."
done <<<"${releases}"

git -C "${WORK}" config user.name "${AUTHOR}"
git -C "${WORK}" config user.email "${EMAIL}"
git -C "${WORK}" checkout --quiet -b "${BRANCH}"
git -C "${WORK}" add docs/index.yaml

echo ">> Pushing ${BRANCH}"
git -C "${WORK}" commit --quiet -m "${TITLE}"
git -C "${WORK}" push --quiet origin "${BRANCH}"

echo ">> Opening the pull request"
GH_TOKEN="${TOKEN}" gh pr create --repo "${REPO}" --base "${BASE}" --head "${BRANCH}" \
  --title "${TITLE}" \
  --body "${body}"
