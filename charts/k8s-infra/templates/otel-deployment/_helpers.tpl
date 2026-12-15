{{/*
Helpers of the otel-deployment Deployment: its names, labels, image pull secrets and collector config.
Each takes the chart context.
*/}}

{{/*
The deployment's fully qualified name, shared by its objects.
*/}}
{{- define "otelDeployment.fullname" -}}
{{- printf "%s-%s" (include "k8s-infra.fullname" .) .Values.otelDeployment.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
The deployment's component name: otelDeployment.name, else otel-deployment.
*/}}
{{- define "otelDeployment.name" -}}
{{ default "otel-deployment" .Values.otelDeployment.name }}
{{- end }}

{{/*
The deployment's labels: the chart's labels and the deployment's selector labels.
*/}}
{{- define "otelDeployment.labels" -}}
{{ include "k8s-infra.labels" . }}
{{ include "otelDeployment.selectorLabels" . }}
{{- end }}

{{/*
The deployment's selector labels.
*/}}
{{- define "otelDeployment.selectorLabels" -}}
app.kubernetes.io/name: {{ include "k8s-infra.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: {{ include "otelDeployment.name" . }}
{{- end }}

{{/*
The ServiceAccount the deployment runs as: serviceAccount.name, else the deployment's fullname when created, else default.
*/}}
{{- define "otelDeployment.serviceAccountName" -}}
{{- if .Values.otelDeployment.serviceAccount.create }}
{{- default (include "otelDeployment.fullname" .) .Values.otelDeployment.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.otelDeployment.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
The deployment's ClusterRole name: clusterRole.name, else <fullname>-<namespace> when created, else default.
*/}}
{{- define "otelDeployment.clusterRoleName" -}}
{{- if .Values.otelDeployment.clusterRole.create }}
{{- $clusterRole := printf "%s-%s" (include "otelDeployment.fullname" .) (include "k8s-infra.namespace" .) }}
{{- default $clusterRole .Values.otelDeployment.clusterRole.name }}
{{- else }}
{{- default "default" .Values.otelDeployment.clusterRole.name }}
{{- end }}
{{- end }}

{{/*
The deployment's imagePullSecrets field after a newline: global names, then the deployment's; empty when none.
*/}}
{{- define "otelDeployment.imagePullSecrets" -}}
{{- if or .Values.global.imagePullSecrets .Values.otelDeployment.imagePullSecrets }}
imagePullSecrets:
{{- range .Values.global.imagePullSecrets }}
  - name: {{ . }}
{{- end }}
{{- range .Values.otelDeployment.imagePullSecrets }}
  - name: {{ . }}
{{- end }}
{{- end }}
{{- end }}

{{/*
The deployment's collector config: otelDeployment.config with each enabled preset applied, in this order.
The presets read a copy of the chart context; the otelDeployment values are not merged into it.
*/}}
{{- define "otelDeployment.config" -}}
{{- $values := deepCopy .Values }}
{{- $context := dict "Values" $values | mustMergeOverwrite (deepCopy .) }}
{{- $config := $context.Values.otelDeployment.config | toYaml | fromYaml }}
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
{{- if .Values.presets.resourceDetection.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.resourceDetectionDeployment"
  "field" "processors"
  "component" "resourcedetection"
  "prepend" (list "logs" "metrics" "traces" "metrics/internal" "metrics/scraper" "logs/self_logs")
) | fromYaml }}
{{- end }}
{{- if .Values.presets.kubernetesAttributes.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.kubernetesAttributesDeployment"
  "field" "processors"
  "component" "k8sattributes"
  "prepend" (list "logs" "metrics" "traces" "metrics/internal")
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
{{- if .Values.presets.clusterMetrics.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.clusterMetrics"
  "field" "receivers"
  "component" "k8s_cluster"
  "append" (list "metrics/internal")
) | fromYaml }}
{{- end }}
{{- if .Values.presets.prometheus.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.prometheus"
  "field" "receivers"
  "component" "prometheus/scraper"
  "append" (list "metrics/scraper")
) | fromYaml }}
{{- end }}
{{- if .Values.presets.k8sEvents.enabled }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.k8sEvents"
  "field" "receivers"
  "component" "k8s_events"
  "append" (list "logs")
) | fromYaml }}
{{- end }}
{{- if and .Values.presets.k8sEvents.enabled .Values.presets.k8sEvents.namespaceAsResourceAttribute }}
{{- $config = include "k8s-infra.config.applyPreset" (dict "context" $context "config" $config
  "preset" "k8s-infra.config.k8sEventsNamespace"
  "field" "processors"
  "component" "groupbyattrs/k8s_events"
  "prepend" (list "logs")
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
{{- if or (eq (len (index (index $config.service.pipelines "metrics/internal") "receivers")) 0) (eq (len (index (index $config.service.pipelines "metrics/internal") "exporters")) 0) }}
{{- $_ := unset $config.service.pipelines "metrics/internal" }}
{{- end }}
{{- if or (eq (len (index (index $config.service.pipelines "metrics/scraper") "receivers")) 0) (eq (len (index (index $config.service.pipelines "metrics/scraper") "exporters")) 0) }}
{{- $_ := unset $config.service.pipelines "metrics/scraper" }}
{{- end }}
{{- if or (eq (len $config.service.pipelines.logs.receivers) 0) (eq (len $config.service.pipelines.logs.exporters) 0) }}
{{- $_ := unset $config.service.pipelines "logs" }}
{{- end }}
{{- tpl (toYaml $config) . }}
{{- end }}
