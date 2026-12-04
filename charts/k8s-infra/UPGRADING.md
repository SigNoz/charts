# Upgrading the k8s-infra Helm Chart

This file lists what to change when you upgrade to each version of the k8s-infra Helm Chart (`k8s-infra`).

- [0.18.0](#0180)

If you run into an issue during an upgrade, open a [GitHub issue](https://github.com/SigNoz/charts/issues) or ask in the [SigNoz Slack community](https://signoz.io/slack).

<a id="0180"></a>
## 0.18.0

- The agent mounts the node's `/var/lib/docker/containers` only when `presets.logsCollection.enabled` or `presets.selfTelemetry.logs.enabled` is true. If you turned log collection off and read container logs with your own receiver on nodes that use the Docker runtime, mount that directory with `otelAgent.extraVolumes` and `otelAgent.extraVolumeMounts`.
- `otelDeployment.replicaCount` now exists and defaults to `1`, and the chart sets the Deployment's replicas from it. If you scaled the Deployment outside Helm, set `otelDeployment.replicaCount` to keep your replica count.
- `presets.resourceDetection.envResourceAttributes` now applies to the Deployment collector as well as the agent, so cluster metrics and Kubernetes events gain those attributes.
