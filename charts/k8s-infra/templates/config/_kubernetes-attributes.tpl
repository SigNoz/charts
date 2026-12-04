{{/*
Collector-config presets for presets.kubernetesAttributes: the k8sattributes processor, one variant
for the agent and one for the deployment. Each takes the render context.
*/}}

{{/*
The agent's k8sattributes processor, with the filter, pod association and extraction from the preset.
*/}}
{{- define "k8s-infra.config.kubernetesAttributesAgent" -}}
processors:
  k8sattributes:
    passthrough: {{ .Values.presets.kubernetesAttributes.passthrough }}
    filter:
      {{- toYaml .Values.presets.kubernetesAttributes.filter | nindent 6 }}
    pod_association:
    {{ range $association := .Values.presets.kubernetesAttributes.podAssociation }}
      - {{ toYaml $association | nindent 8 }}
    {{ end }}
    extract:
      metadata:
        {{ toYaml .Values.presets.kubernetesAttributes.extractMetadatas | nindent 8 }}
      annotations:
        {{ toYaml .Values.presets.kubernetesAttributes.extractAnnotations | nindent 8 }}
      labels:
        {{ toYaml .Values.presets.kubernetesAttributes.extractLabels | nindent 8 }}
{{- end }}

{{/*
The deployment's k8sattributes processor: no passthrough and no filter, metadata extraction only.
*/}}
{{- define "k8s-infra.config.kubernetesAttributesDeployment" -}}
processors:
  k8sattributes:
    passthrough: false
    pod_association:
    {{ range $association := .Values.presets.kubernetesAttributes.podAssociation }}
      - {{ toYaml $association | nindent 8 }}
    {{ end }}
    extract:
      metadata:
        {{ toYaml .Values.presets.kubernetesAttributes.extractMetadatas | nindent 8 }}
{{- end }}
