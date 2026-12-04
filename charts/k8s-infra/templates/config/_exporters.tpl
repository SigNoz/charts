{{/*
Collector-config presets for presets.debugExporter and presets.otlpExporter / otlphttpExporter.
Each takes the render context and is applied with k8s-infra.config.applyPreset.
*/}}

{{/*
The debug exporter, set from presets.debugExporter, else from the older presets.loggingExporter.
*/}}
{{- define "k8s-infra.config.debugExporter" -}}
{{- $exporterConfig := .Values.presets.debugExporter -}}
{{- if and (not .Values.presets.debugExporter.enabled) .Values.presets.loggingExporter -}}
  {{- $exporterConfig = .Values.presets.loggingExporter -}}
{{- end -}}
exporters:
  debug:
    {{- with $exporterConfig }}
    verbosity: {{ .verbosity }}
    sampling_initial: {{ .samplingInitial }}
    sampling_thereafter: {{ .samplingThereafter }}
    {{- end }}
{{- end }}

{{/*
The OTLP exporter to the OTLP endpoint, with the TLS files when otelTlsSecrets is enabled.
*/}}
{{- define "k8s-infra.config.otlpExporter" -}}
exporters:
{{- if .Values.presets.otlphttpExporter.enabled}}
  otlphttp:
{{- else }}
  otlp:
{{- end}}
    endpoint: ${env:OTEL_EXPORTER_OTLP_ENDPOINT}
    tls:
      insecure: {{ .Values.otelInsecure}}
      insecure_skip_verify: {{ .Values.insecureSkipVerify }}
      {{- if .Values.otelTlsSecrets.enabled }}
      {{- if or .Values.otelTlsSecrets.existingSecretName (and .Values.otelTlsSecrets.certificate .Values.otelTlsSecrets.key) }}
      cert_file: ${env:OTEL_SECRETS_PATH}/cert.pem
      key_file: ${env:OTEL_SECRETS_PATH}/key.pem
      {{- end }}
      {{- if .Values.otelTlsSecrets.ca }}
      ca_file: ${env:OTEL_SECRETS_PATH}/ca.pem
      {{- end }}
      {{- end }}
    headers:
      "signoz-ingestion-key": "${env:SIGNOZ_API_KEY}"
{{- end }}
