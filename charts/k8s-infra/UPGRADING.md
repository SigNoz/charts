# Upgrading the k8s-infra Helm Chart

This file lists what to change when you upgrade to each version of the k8s-infra Helm Chart (`k8s-infra`).

- [0.19.0](#0190)
- [0.18.0](#0180)

If you run into an issue during an upgrade, open a [GitHub issue](https://github.com/SigNoz/charts/issues) or ask in the [SigNoz Slack community](https://signoz.io/slack).

<a id="0190"></a>
## 0.19.0

- Kubernetes events now carry `k8s.namespace.name` as a resource attribute. `presets.k8sEvents.namespaceAsResourceAttribute` controls this and defaults to `true`.
- Events stored before the upgrade keep `k8s.namespace.name` as a log attribute until the logs retention period removes them. Until then, a filter on `attribute.k8s.namespace.name` matches only events from before the upgrade.
- To keep the previous behaviour, set `presets.k8sEvents.namespaceAsResourceAttribute: false`.
- If several clusters send to one SigNoz, upgrade them together.

<a id="0180"></a>
## 0.18.0

- The agent mounts the node's `/var/lib/docker/containers` only when `presets.logsCollection.enabled` or `presets.selfTelemetry.logs.enabled` is true. If you turned log collection off and read container logs with your own receiver on nodes that use the Docker runtime, mount that directory with `otelAgent.extraVolumes` and `otelAgent.extraVolumeMounts`.
- `otelDeployment.replicaCount` now exists and defaults to `1`, and the chart sets the Deployment's replicas from it. If you scaled the Deployment outside Helm, set `otelDeployment.replicaCount` to keep your replica count.
- `presets.resourceDetection.envResourceAttributes` now applies to the Deployment collector as well as the agent, so cluster metrics and Kubernetes events gain those attributes.
- The collectors send the ingestion key in the `signoz-ingestion-key` header in place of `signoz-access-token`, which is deprecated; see the [SigNoz Cloud ingestion overview](https://signoz.io/docs/ingestion/signoz-cloud/overview/). If a proxy between the collectors and SigNoz reads `signoz-access-token`, or you set that header by name in `otelAgent.config` or `otelDeployment.config`, switch to `signoz-ingestion-key`.

### Renamed values

The old keys still work in 0.18.0 and print a deprecation notice after install.

| Old key | New key |
|---|---|
| `signozApiKey` | `signozIngestionKey` |
| `apiKeyExistingSecretName` | `signozIngestionKeyExistingSecret` |
| `apiKeyExistingSecretKey` | `signozIngestionKeyExistingSecretKey` |
| `presets.selfTelemetry.signozApiKey` | `presets.selfTelemetry.signozIngestionKey` |
| `presets.selfTelemetry.apiKeyExistingSecretName` | `presets.selfTelemetry.signozIngestionKeyExistingSecret` |
| `presets.selfTelemetry.apiKeyExistingSecretKey` | `presets.selfTelemetry.signozIngestionKeyExistingSecretKey` |
