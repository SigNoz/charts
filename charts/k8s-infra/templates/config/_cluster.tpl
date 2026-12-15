{{/*
Collector-config presets for presets.clusterMetrics and presets.k8sEvents: cluster-wide metrics and events.
Each takes the render context and is applied with k8s-infra.config.applyPreset.
*/}}

{{/*
The k8s_cluster receiver.
*/}}
{{- define "k8s-infra.config.clusterMetrics" -}}
receivers:
  k8s_cluster:
    collection_interval: {{ .Values.presets.clusterMetrics.collectionInterval }}
    node_conditions_to_report:
      {{- toYaml .Values.presets.clusterMetrics.nodeConditionsToReport | nindent 6 }}
    allocatable_types_to_report:
      {{- toYaml .Values.presets.clusterMetrics.allocatableTypesToReport | nindent 6 }}
    metrics:
      {{- toYaml .Values.presets.clusterMetrics.metrics | nindent 6 }}
    resource_attributes:
      {{- toYaml .Values.presets.clusterMetrics.resourceAttributes | nindent 6 }}
{{- end }}

{{/*
The k8s_events receiver, watching every namespace unless namespaces is set.
*/}}
{{- define "k8s-infra.config.k8sEvents" -}}
receivers:
  k8s_events:
    auth_type: {{ .Values.presets.k8sEvents.authType }}
    {{- if gt (len .Values.presets.k8sEvents.namespaces) 0 }}
    namespaces:
      {{- toYaml .Values.presets.k8sEvents.namespaces | nindent 6 }}
    {{- end }}
{{- end }}

{{/*
The groupbyattrs processor that moves k8s.namespace.name on events from the log record to the resource.
*/}}
{{- define "k8s-infra.config.k8sEventsNamespace" -}}
processors:
  groupbyattrs/k8s_events:
    keys:
      - k8s.namespace.name
{{- end }}
