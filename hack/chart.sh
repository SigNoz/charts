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
# packaged charts in .cr-release-packages. Needs git, gh and cr on PATH.
#
# Usage: hack/chart.sh
#
# Environment:
#   GITHUB_TOKEN  token allowed to push to CHARTS_REPO and open pull requests on
#                 it. Read from the environment rather than an argument so that
#                 it stays out of the process list.
#   GIT_USER      name recorded as the author of the index commit
#   GIT_EMAIL     email recorded as the author of the index commit
#   GITHUB_SHA    commit the release ran on; names the branch
#   CHARTS_REPO   chart repository, defaults to SigNoz/charts
#   CHARTS_BASE   branch the index is read from and the pull request targets,
#                 defaults to main
#
# Doing nothing is a success: the script exits 0 when the index branch is
# already on the remote, or when the index already has the released charts.

set -euo pipefail

readonly TOKEN="${GITHUB_TOKEN:?GITHUB_TOKEN is required}"
readonly AUTHOR="${GIT_USER:?GIT_USER is required}"
readonly EMAIL="${GIT_EMAIL:?GIT_EMAIL is required}"
readonly SHA="${GITHUB_SHA:?GITHUB_SHA is required}"
readonly REPO="${CHARTS_REPO:-SigNoz/charts}"
readonly BASE="${CHARTS_BASE:-main}"

readonly PACKAGES="${PWD}/.cr-release-packages"
readonly BRANCH="release/index-${SHA::7}"

WORK="$(mktemp -d)"
readonly WORK
trap 'rm -rf "${WORK}"' EXIT

echo ">> Cloning ${REPO}"
# Anonymously, so that the token never reaches the fetch URL. It is needed for
# the push and for the pull request only.
git clone --quiet --depth 1 --branch "${BASE}" "https://github.com/${REPO}.git" "${WORK}"
git -C "${WORK}" remote set-url --push origin "https://x-access-token:${TOKEN}@github.com/${REPO}.git"

if git -C "${WORK}" ls-remote --exit-code --heads origin "${BRANCH}" >/dev/null; then
  echo ">> Branch ${BRANCH} already exists, nothing to do"
  exit 0
fi

echo ">> Updating the chart index"
# cr reads the index from origin/${BASE} of the repository it runs in, so it
# runs in the clone, whose origin/${BASE} is the commit the branch is cut from.
(
  cd "${WORK}"
  CR_TOKEN="${TOKEN}" cr index \
    --owner "${REPO%%/*}" \
    --git-repo "${REPO#*/}" \
    --package-path "${PACKAGES}" \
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

body="#### Chores"$'\n'
for package in "${PACKAGES}"/*.tgz; do
  body+=$'\n'"- Add \`$(basename "${package}" .tgz)\` to the chart index."
done

git -C "${WORK}" config user.name "${AUTHOR}"
git -C "${WORK}" config user.email "${EMAIL}"
git -C "${WORK}" checkout --quiet -b "${BRANCH}"
git -C "${WORK}" add docs/index.yaml

echo ">> Pushing ${BRANCH}"
git -C "${WORK}" commit --quiet -m "chore(release): update the chart index"
git -C "${WORK}" push --quiet origin "${BRANCH}"

echo ">> Opening the pull request"
GH_TOKEN="${TOKEN}" gh pr create --repo "${REPO}" --base "${BASE}" --head "${BRANCH}" \
  --title "chore(release): update the chart index" \
  --body "${body}"
