{{/*
Collector-config presets for presets.selfTelemetry: the collectors' own traces, metrics and logs.
Each takes the render context and is applied with k8s-infra.config.applyPreset.
*/}}

{{/*
The collector's own traces, sent to presets.selfTelemetry.endpoint, else the OTLP endpoint.
*/}}
{{- define "k8s-infra.config.selfTelemetryTraces" -}}
service:
  telemetry:
    traces:
      processors:
      - batch:
          exporter:
            otlp:
              protocol: http/protobuf
              endpoint: {{ if .Values.presets.selfTelemetry.endpoint -}}{{ .Values.presets.selfTelemetry.endpoint }}{{- else -}}${env:OTEL_EXPORTER_OTLP_ENDPOINT}{{ end }}
              insecure: {{ if .Values.presets.selfTelemetry.endpoint -}}{{ .Values.presets.selfTelemetry.insecure }}{{- else -}}{{ .Values.otelInsecure }}{{ end }}
              compression: gzip
              headers:
                "signoz-ingestion-key": "${env:SIGNOZ_SELF_TELEMETRY_API_KEY}"
      propagators:
      - tracecontext
      - b3
{{- end }}

{{/*
The collector's own metrics, sent to presets.selfTelemetry.endpoint, else the OTLP endpoint.
*/}}
{{- define "k8s-infra.config.selfTelemetryMetrics" -}}
service:
  telemetry:
    metrics:
      level: detailed
      readers:
        - periodic:
            exporter:
              otlp:
                protocol: http/protobuf
                endpoint: {{ if .Values.presets.selfTelemetry.endpoint -}}{{ .Values.presets.selfTelemetry.endpoint }}{{- else -}}${env:OTEL_EXPORTER_OTLP_ENDPOINT}{{ end }}
                insecure: {{ if .Values.presets.selfTelemetry.endpoint -}}{{ .Values.presets.selfTelemetry.insecure }}{{- else -}}{{ .Values.otelInsecure }}{{ end }}
                compression: gzip
                headers:
                  "signoz-ingestion-key": "${env:SIGNOZ_SELF_TELEMETRY_API_KEY}"
{{- end }}

{{/*
The resource attributes of the collector's own traces and metrics.
*/}}
{{- define "k8s-infra.config.selfTelemetryResource" -}}
service:
  telemetry:
    resource:
      k8s.pod.name: ${env:K8S_POD_NAME}
      k8s.container.name: ${env:K8S_CONTAINER_NAME}
      k8s.node.name: ${env:K8S_NODE_NAME}
      k8s.namespace.name: ${env:K8S_NAMESPACE}
      k8s.cluster.name: ${env:K8S_CLUSTER_NAME}
{{- end }}

{{/*
The collector's own error logs, read from its pod log files into the logs/self_logs pipeline.
*/}}
{{- define "k8s-infra.config.selfTelemetryLogs" -}}
receivers:
  filelog/self_logs:
    include:
      - /var/log/pods/{{ include "k8s-infra.namespace" . }}_{{ .Release.Name }}*-k8s-infra-*/*/*.log
    start_at: {{ .Values.presets.logsCollection.startAt }}
    include_file_path: {{ .Values.presets.logsCollection.includeFilePath }}
    include_file_name: {{ .Values.presets.logsCollection.includeFileName }}
    {{- if .Values.presets.logsCollection.multiline }}
    multiline:
      {{- toYaml .Values.presets.logsCollection.multiline | nindent 6 }}
    {{- end }}
    operators:
    {{ range $operators := .Values.presets.logsCollection.operators }}
      - {{ toYaml $operators | nindent 8 }}
    {{ end }}
processors:
  filter/non_error_logs:
    logs:
      log_record:
        - 'not IsMatch(body, ".*error.*")'
service:
  pipelines:
    logs/self_logs:
      exporters: [otlphttp/self_telemetry]
      # we want to send only error logs
      processors: [filter/non_error_logs]
      receivers: [filelog/self_logs]
{{- end }}

{{/*
The otlphttp/self_telemetry exporter of the self-telemetry logs pipeline.
*/}}
{{- define "k8s-infra.config.selfTelemetryExporter" -}}
exporters:
  otlphttp/self_telemetry:
    endpoint: {{ if .Values.presets.selfTelemetry.endpoint -}}{{ .Values.presets.selfTelemetry.endpoint }}{{- else -}}${env:OTEL_EXPORTER_OTLP_ENDPOINT}{{- end }}
    tls:
      insecure: {{ if .Values.presets.selfTelemetry.endpoint }}{{ .Values.presets.selfTelemetry.insecure }}{{ else }}{{ .Values.otelInsecure }}{{ end }}
      insecure_skip_verify: {{ if .Values.presets.selfTelemetry.endpoint }}{{ .Values.presets.selfTelemetry.insecureSkipVerify }}{{ else }}{{ .Values.insecureSkipVerify }}{{ end }}
    headers:
      "signoz-ingestion-key": "${env:SIGNOZ_SELF_TELEMETRY_API_KEY}"
{{- end }}
