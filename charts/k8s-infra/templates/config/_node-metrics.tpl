{{/*
Collector-config presets for presets.hostMetrics and presets.kubeletMetrics: the node's own metrics.
Each takes the render context and is applied with k8s-infra.config.applyPreset.
*/}}

{{/*
The hostmetrics receiver, reading the host filesystem under rootPath except on GKE Autopilot.
*/}}
{{- define "k8s-infra.config.hostMetrics" -}}
receivers:
  hostmetrics:
    collection_interval: {{ .Values.presets.hostMetrics.collectionInterval }}
{{- if and (ne .Values.global.cloud "gcp/autogke") (ne .Values.presets.hostMetrics.rootPath "") }}
    root_path: {{.Values.presets.hostMetrics.rootPath | default "/hostfs"}}
{{- end }}
    scrapers:
    {{ range $key, $val := .Values.presets.hostMetrics.scrapers }}
      {{ $key }}: {{- $val | toYaml | nindent 8 }}
    {{ end }}
{{- end }}

{{/*
The kubeletstats receiver; on GKE Autopilot without extra metadata labels or utilization metrics.
*/}}
{{- define "k8s-infra.config.kubeletMetrics" -}}
receivers:
  kubeletstats:
    collection_interval: {{ .Values.presets.kubeletMetrics.collectionInterval }}
    auth_type: {{ .Values.presets.kubeletMetrics.authType }}
    endpoint: {{ .Values.presets.kubeletMetrics.endpoint }}
    insecure_skip_verify: {{ default true .Values.presets.kubeletMetrics.insecureSkipVerify }}
    node: ${env:K8S_NODE_NAME}
    k8s_api_config:
      auth_type: serviceAccount
    extra_metadata_labels:
    {{- if ne .Values.global.cloud "gcp/autogke"}}
      {{ toYaml .Values.presets.kubeletMetrics.extraMetadataLabels | nindent 6 }}
    {{- end}}
    metric_groups:
      {{ toYaml .Values.presets.kubeletMetrics.metricGroups | nindent 6 }}
    metrics:
{{- if eq .Values.global.cloud "gcp/autogke" }}
  # Disable request/limit utilization metrics on gcp/autogke
  {{- $patched := dict }}
  {{- range $metricName, $metric := .Values.presets.kubeletMetrics.metrics }}
    {{- $patchedMetric := deepCopy $metric }}
    {{- if regexMatch `_(request|limit)_utilization$` $metricName }}
      {{- $_ := set $patchedMetric "enabled" false }}
    {{- end }}
    {{- $_ := set $patched $metricName $patchedMetric }}
  {{- end }}
{{ toYaml $patched | nindent 6 }}
{{- else }}
{{ toYaml .Values.presets.kubeletMetrics.metrics | nindent 6 }}
{{- end }}
{{- end }}
