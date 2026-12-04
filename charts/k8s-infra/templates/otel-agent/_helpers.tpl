{{/*
Helpers of the otel-agent DaemonSet: its names, labels, image pull secrets and collector config.
Each takes the chart context.
*/}}

{{/*
The agent's fully qualified name, shared by its objects.
*/}}
{{- define "otelAgent.fullname" -}}
{{- printf "%s-%s" (include "k8s-infra.fullname" .) .Values.otelAgent.name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
The agent's component name: otelAgent.name, else otel-agent.
*/}}
{{- define "otelAgent.name" -}}
{{ default "otel-agent" .Values.otelAgent.name }}
{{- end }}

{{/*
The agent's labels: the chart's labels and the agent's selector labels.
*/}}
{{- define "otelAgent.labels" -}}
{{ include "k8s-infra.labels" . }}
{{ include "otelAgent.selectorLabels" . }}
{{- end }}

{{/*
The agent's selector labels.
*/}}
{{- define "otelAgent.selectorLabels" -}}
app.kubernetes.io/name: {{ include "k8s-infra.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: {{ include "otelAgent.name" . }}
{{- end }}

{{/*
The ServiceAccount the agent runs as: serviceAccount.name, else the agent's fullname when created, else default.
*/}}
{{- define "otelAgent.serviceAccountName" -}}
{{- if .Values.otelAgent.serviceAccount.create }}
{{- default (include "otelAgent.fullname" .) .Values.otelAgent.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.otelAgent.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
The agent's ClusterRole name: clusterRole.name, else <fullname>-<namespace> when created, else default.
*/}}
{{- define "otelAgent.clusterRoleName" -}}
{{- if .Values.otelAgent.clusterRole.create }}
{{- $clusterRole := printf "%s-%s" (include "otelAgent.fullname" .) (include "k8s-infra.namespace" .) }}
{{- default $clusterRole .Values.otelAgent.clusterRole.name }}
{{- else }}
{{- default "default" .Values.otelAgent.clusterRole.name }}
{{- end }}
{{- end }}

{{/*
The agent's imagePullSecrets field after a newline: global names, then the agent's; empty when none.
*/}}
{{- define "otelAgent.imagePullSecrets" -}}
{{- if or .Values.global.imagePullSecrets .Values.otelAgent.imagePullSecrets }}
imagePullSecrets:
{{- range .Values.global.imagePullSecrets }}
  - name: {{ . }}
{{- end }}
{{- range .Values.otelAgent.imagePullSecrets }}
  - name: {{ . }}
{{- end }}
{{- end }}
{{- end }}

{{/*
The agent's collector config: otelAgent.config with each enabled preset applied, in this order.
The presets read the chart context with the otelAgent values merged over the top-level values.
*/}}
{{- define "otelAgent.config" -}}
{{- $values := deepCopy .Values.otelAgent }}
{{- $context := dict "Values" $values | mustMergeOverwrite (deepCopy .) }}
{{- $config := $context.Values.otelAgent.config | toYaml | fromYaml }}
{{- if .Values.presets.selfTelemetry.traces.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.selfTelemetryTraces"
) | fromYaml }}
{{- end }}
{{- if .Values.presets.selfTelemetry.metrics.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.selfTelemetryMetrics"
) | fromYaml }}
{{- end }}
{{- if or .Values.presets.selfTelemetry.metrics.enabled .Values.presets.selfTelemetry.traces.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.selfTelemetryResource"
) | fromYaml }}
{{- end }}
{{- if .Values.presets.selfTelemetry.logs.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.selfTelemetryLogs"
) | fromYaml }}
{{- end }}
{{- if .Values.presets.logsCollection.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.logsCollection"
  "field" "receivers"
  "component" "filelog/k8s"
  "append" (list "logs")
) | fromYaml }}
{{- end }}
{{- if .Values.presets.hostMetrics.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.hostMetrics"
  "field" "receivers"
  "component" "hostmetrics"
  "append" (list "metrics")
) | fromYaml }}
{{- end }}
{{- if .Values.presets.kubeletMetrics.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.kubeletMetrics"
  "field" "receivers"
  "component" "kubeletstats"
  "append" (list "metrics")
) | fromYaml }}
{{- end }}
{{- if .Values.presets.kubernetesAttributes.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.kubernetesAttributesAgent"
  "field" "processors"
  "component" "k8sattributes"
  "prepend" (list "logs" "metrics" "traces" "metrics/internal" "metrics/scraper")
) | fromYaml }}
{{- end }}
{{- if .Values.presets.resourceDetection.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.resourceDetectionAgent"
  "field" "processors"
  "component" "resourcedetection"
  "prepend" (list "logs" "metrics" "traces" "metrics/internal" "metrics/scraper" "logs/self_logs")
) | fromYaml }}
{{- end }}
{{- if .Values.global.deploymentEnvironment }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.deploymentEnvironment"
  "field" "processors"
  "component" "resource/deployenv"
  "prepend" (list "logs" "metrics" "traces" "metrics/internal" "metrics/scraper")
) | fromYaml }}
{{- end }}
{{- if or (and .Values.presets.debugExporter .Values.presets.debugExporter.enabled) (and .Values.presets.loggingExporter .Values.presets.loggingExporter.enabled) }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.debugExporter"
  "field" "exporters"
  "component" "debug"
  "append" (list "logs")
  "prepend" (list "metrics" "traces" "metrics/internal" "metrics/scraper")
) | fromYaml }}
{{- end }}
{{- if .Values.presets.selfTelemetry.logs.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.selfTelemetryExporter"
) | fromYaml }}
{{- end }}
{{- if or .Values.presets.otlpExporter.enabled .Values.presets.otlphttpExporter.enabled }}
{{- $otlpExporter := "otlp" }}
{{- if $context.Values.presets.otlphttpExporter.enabled }}
{{- $otlpExporter = "otlphttp" }}
{{- end }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.otlpExporter"
  "field" "exporters"
  "component" $otlpExporter
  "append" (list "logs")
  "prepend" (list "metrics" "traces" "metrics/internal" "metrics/scraper")
) | fromYaml }}
{{- end }}
{{- if or (eq (len $config.service.pipelines.logs.receivers) 0) (eq (len $config.service.pipelines.logs.exporters) 0) }}
{{- $_ := unset $config.service.pipelines "logs" }}
{{- end }}
{{- if or (eq (len $config.service.pipelines.metrics.receivers) 0) (eq (len $config.service.pipelines.metrics.exporters) 0) }}
{{- $_ := unset $config.service.pipelines "metrics" }}
{{- end }}
{{- if or (eq (len $config.service.pipelines.traces.receivers) 0) (eq (len $config.service.pipelines.traces.exporters) 0) }}
{{- $_ := unset $config.service.pipelines "traces" }}
{{- end }}
{{- tpl (toYaml $config) . }}
{{- end }}
