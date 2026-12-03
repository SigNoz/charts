{{/*
Collector-config preset for presets.logsCollection: container logs read from the node's log files.
It takes the render context and is applied with k8s-infra.config.applyPreset.
*/}}

{{/*
The filelog/k8s receiver, with the include and exclude lists from the whitelist and blacklist.
*/}}
{{- define "k8s-infra.config.logsCollection" -}}
receivers:
  filelog/k8s:
    # Include logs from all container
    include:
      # Whitelist specific namespaces, pods or containers if enabled
      {{- if .Values.presets.logsCollection.whitelist.enabled }}
      {{- $namespaces := .Values.presets.logsCollection.whitelist.namespaces }}
      {{- $pods := .Values.presets.logsCollection.whitelist.pods }}
      {{- $containers := .Values.presets.logsCollection.whitelist.containers }}
      {{- $additionalInclude := .Values.presets.logsCollection.whitelist.additionalInclude }}
      # Include specific container's logs using whitelist config.
      # The file format is /var/log/pods/<namespace_name>_<pod_name>_<pod_uid>/<container_name>/<run_id>.log
      {{- if .Values.presets.logsCollection.whitelist.signozLogs }}
      - /var/log/pods/{{ .Release.Namespace }}_{{ .Release.Name }}*-signoz-*/*/*.log
      {{- if and .Values.namespace (ne .Release.Namespace .Values.namespace) }}
      - /var/log/pods/{{ include "k8s-infra.namespace" . }}_{{ .Release.Name }}*-signoz-*/*/*.log
      {{- end }}
      {{- end }}
      {{- range $namespace := $namespaces }}
      - /var/log/pods/{{ $namespace }}_*/*/*.log
      {{- end }}
      {{- range $pod := $pods }}
      - /var/log/pods/*_{{ $pod }}*_*/*/*.log
      {{- end }}
      {{- range $container := $containers }}
      - /var/log/pods/*_*_*/{{ $container }}/*.log
      {{- end }}
      {{- range $includes := $additionalInclude }}
      - {{ $includes }}
      {{- end }}
      {{- else }}
      {{ toYaml .Values.presets.logsCollection.include | nindent 6 }}
      {{- end }}
    # Blacklist specific namespaces, pods or containers if enabled
    {{- if .Values.presets.logsCollection.blacklist.enabled }}
    {{- $namespaces := .Values.presets.logsCollection.blacklist.namespaces }}
    {{- $pods := .Values.presets.logsCollection.blacklist.pods }}
    {{- $containers := .Values.presets.logsCollection.blacklist.containers }}
    {{- $additionalExclude := .Values.presets.logsCollection.blacklist.additionalExclude }}
    # Exclude specific container's logs using blacklist config or includeSigNozLogs flag.
    # The file format is /var/log/pods/<namespace_name>_<pod_name>_<pod_uid>/<container_name>/<run_id>.log
    exclude:
      {{- if .Values.presets.logsCollection.blacklist.signozLogs }}
      - /var/log/pods/{{ .Release.Namespace }}_{{ .Release.Name }}*-signoz-*/*/*.log
      - /var/log/pods/{{ .Release.Namespace }}_{{ .Release.Name }}*-k8s-infra-*/*/*.log
      {{- if and .Values.namespace (ne .Release.Namespace .Values.namespace) }}
      - /var/log/pods/{{ include "k8s-infra.namespace" . }}_{{ .Release.Name }}*-signoz-*/*/*.log
      - /var/log/pods/{{ .Values.namespace }}_{{ .Release.Name }}*-k8s-infra-*/*/*.log
      {{- end }}
      {{- end }}
      {{- range $namespace := $namespaces }}
      - /var/log/pods/{{ $namespace }}_*/*/*.log
      {{- end }}
      {{- range $pod := $pods }}
      - /var/log/pods/*_{{ $pod }}*_*/*/*.log
      {{- end }}
      {{- range $container := $containers }}
      - /var/log/pods/*_*_*/{{ $container }}/*.log
      {{- end }}
      {{- range $excludes := $additionalExclude }}
      - {{ $excludes }}
      {{- end }}
    {{- else }}
    exclude: []
    {{- end }}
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
{{- end }}
