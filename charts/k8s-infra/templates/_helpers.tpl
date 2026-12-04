{{/*
Chart-level helpers: the chart's names and labels, the env blocks both collectors share, the image,
the TLS Secret, the Service ports and the Ingress API checks.
*/}}

{{/*
The chart name: nameOverride, else the chart's own name.
*/}}
{{- define "k8s-infra.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
The chart's fully qualified name, the prefix of every object name; at most 63 characters.
*/}}
{{- define "k8s-infra.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
The namespace the chart installs into: namespace, else the release namespace.
*/}}
{{- define "k8s-infra.namespace" -}}
{{- default .Release.Namespace .Values.namespace }}
{{- end -}}

{{/*
The labels every object of the chart carries, additionalLabels included; never selector labels.
*/}}
{{- define "k8s-infra.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.additionalLabels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
The env entries both collectors use to export over OTLP, each entry starting on a new line.
*/}}
{{- define "k8s-infra.otlpEnv" }}
- name: OTEL_EXPORTER_OTLP_ENDPOINT
  value: {{ include "k8s-infra.otlpEndpoint" . }}
{{- $existingSecret := coalesce .Values.signozIngestionKeyExistingSecret (index .Values "apiKeyExistingSecretName") }}
{{- if or $existingSecret (coalesce .Values.signozIngestionKey (index .Values "signozApiKey")) }}
- name: SIGNOZ_API_KEY
  valueFrom:
    secretKeyRef:
      {{- if $existingSecret }}
      name: {{ $existingSecret }}
      key: {{ required "signozIngestionKeyExistingSecretKey is required when signozIngestionKeyExistingSecret is set" (coalesce .Values.signozIngestionKeyExistingSecretKey (index .Values "apiKeyExistingSecretKey")) }}
      {{- else }}
      name: {{ include "k8s-infra.fullname" . }}-apikey-secret
      key: signoz-apikey
      {{- end }}
{{- end }}
{{- $selfTelemetryExistingSecret := coalesce .Values.presets.selfTelemetry.signozIngestionKeyExistingSecret (index .Values.presets.selfTelemetry "apiKeyExistingSecretName") }}
{{- if or $selfTelemetryExistingSecret (coalesce .Values.presets.selfTelemetry.signozIngestionKey (index .Values.presets.selfTelemetry "signozApiKey")) }}
- name: SIGNOZ_SELF_TELEMETRY_API_KEY
  valueFrom:
    secretKeyRef:
      {{- if $selfTelemetryExistingSecret }}
      name: {{ $selfTelemetryExistingSecret }}
      key: {{ required "presets.selfTelemetry.signozIngestionKeyExistingSecretKey is required when presets.selfTelemetry.signozIngestionKeyExistingSecret is set" (coalesce .Values.presets.selfTelemetry.signozIngestionKeyExistingSecretKey (index .Values.presets.selfTelemetry "apiKeyExistingSecretKey")) }}
      {{- else }}
      name: {{ include "k8s-infra.fullname" . }}-self-telemetry-apikey-secret
      key: signoz-apikey
      {{- end }}
{{- end }}
- name: OTEL_SECRETS_PATH
  value: {{ default "/secrets" .Values.otelTlsSecrets.path }}
- name: K8S_CLUSTER_NAME
  value: {{ default .Values.global.clusterName .Values.clusterName }}
{{- with .Values.global.deploymentEnvironment }}
- name: DEPLOYMENT_ENVIRONMENT
  value: {{ . }}
{{- end }}
{{- end }}

{{/*
The OTLP endpoint the collectors export to: otelCollectorEndpoint, else, when this chart is a
subchart of signoz, that chart's collector Service on port 4318.
*/}}
{{- define "k8s-infra.otlpEndpoint" -}}
{{- if .Values.otelCollectorEndpoint }}
{{- .Values.otelCollectorEndpoint }}
{{- else if not .Chart.IsRoot }}
{{- $signozFullname := printf "%s-signoz" .Release.Name }}
{{- if contains "signoz" .Release.Name }}
{{- $signozFullname = .Release.Name }}
{{- end }}
{{- $collectorHost := printf "%s-otel-collector" ($signozFullname | trunc 63 | trimSuffix "-") | trunc 63 | trimSuffix "-" }}
{{- if and .Values.namespace (ne .Values.namespace .Release.Namespace) }}
{{- $collectorHost = printf "%s.%s.svc.%s" $collectorHost .Release.Namespace (default "cluster.local" .Values.global.clusterDomain) }}
{{- end }}
{{- printf "%s:%s" $collectorHost "4318" }}
{{- end }}
{{- end }}

{{/*
The pod identity env entries, read through the downward API, each entry starting on a new line.
*/}}
{{- define "k8s-infra.kubernetesEnv" }}
- name: K8S_NODE_NAME
  valueFrom:
    fieldRef:
      fieldPath: spec.nodeName
- name: K8S_POD_IP
  valueFrom:
    fieldRef:
      apiVersion: v1
      fieldPath: status.podIP
- name: K8S_HOST_IP
  valueFrom:
    fieldRef:
      fieldPath: status.hostIP
- name: K8S_POD_NAME
  valueFrom:
    fieldRef:
      fieldPath: metadata.name
- name: K8S_POD_UID
  valueFrom:
    fieldRef:
      fieldPath: metadata.uid
- name: K8S_NAMESPACE
  valueFrom:
    fieldRef:
      fieldPath: metadata.namespace
{{- end }}

{{/*
A collector's additionalEnvs as env entries: names uppercased, scalars quoted, a map used as the rest
of the EnvVar; keys in alphabetical order, the first of two that uppercase alike kept.
Takes: the component's additionalEnvs map.
*/}}
{{- define "k8s-infra.additionalEnv" -}}
{{- $env := . -}}
{{- $seen := dict -}}
{{- range keys $env | sortAlpha }}
{{- $value := pluck . $env | first -}}
{{- $name := upper . -}}
{{- if not (hasKey $seen $name) }}
{{- $seen = merge $seen (dict $name true) -}}
{{- $valueType := printf "%T" $value -}}
{{- if eq $valueType "map[string]interface {}" }}
- name: {{ $name }}
{{ toYaml $value | indent 2 -}}
{{- else if eq $valueType "string" }}
- name: {{ $name }}
  value: {{ $value | quote }}
{{- else }}
- name: {{ $name }}
  value: {{ $value | quote }}
{{- end }}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
A collector's image: <registry>/<repository>:<tag>, global.imageRegistry winning over the image's
own registry, and the tag defaulting to the chart's appVersion.
Takes: image (the component's image block) and context (the chart context).
*/}}
{{- define "k8s-infra.image" -}}
{{- $registry := default .image.registry .context.Values.global.imageRegistry -}}
{{- $tag := default .context.Chart.AppVersion .image.tag | toString -}}
{{- if $registry -}}
{{- printf "%s/%s:%s" $registry .image.repository $tag -}}
{{- else -}}
{{- printf "%s:%s" .image.repository $tag -}}
{{- end -}}
{{- end -}}

{{/*
The TLS Secret the collectors mount: otelTlsSecrets.existingSecretName, else the chart's own.
*/}}
{{- define "k8s-infra.tlsSecretName" -}}
{{- if .Values.otelTlsSecrets.existingSecretName }}
{{- .Values.otelTlsSecrets.existingSecretName }}
{{- else }}
{{- include "k8s-infra.fullname" . }}-tls-secrets
{{- end }}
{{- end -}}

{{/*
A collector Service's ports, one per enabled port, each starting on a new line.
Takes: the component's values block (otelAgent or otelDeployment), for service.type and ports.
*/}}
{{- define "k8s-infra.servicePorts" -}}
{{- $serviceType := deepCopy .service.type }}
{{- $ports := deepCopy .ports }}
{{- range $key, $port := $ports }}
{{- if $port.enabled }}
- name: {{ $key }}
  port: {{ $port.servicePort }}
  targetPort: {{ $key }}
  protocol: {{ $port.protocol }}
  {{- if (eq $serviceType "ClusterIP") }}
  nodePort: null
  {{- else if (eq $serviceType "NodePort") }}
  nodePort: {{ $port.nodePort }}
  {{- end }}
{{- end }}
{{- end }}
{{- end }}

{{/*
The Ingress API version the cluster serves: networking.k8s.io/v1 from Kubernetes 1.19, else v1beta1, else extensions/v1beta1.
*/}}
{{- define "k8s-infra.ingressApiVersion" -}}
{{- if and (.Capabilities.APIVersions.Has "networking.k8s.io/v1") (semverCompare ">= 1.19-0" .Capabilities.KubeVersion.Version) -}}
{{- print "networking.k8s.io/v1" -}}
{{- else if .Capabilities.APIVersions.Has "networking.k8s.io/v1beta1" -}}
{{- print "networking.k8s.io/v1beta1" -}}
{{- else -}}
{{- print "extensions/v1beta1" -}}
{{- end -}}
{{- end -}}

{{/*
Whether the Ingress API is networking.k8s.io/v1: "true" or "false".
*/}}
{{- define "k8s-infra.ingressIsStable" -}}
{{- eq (include "k8s-infra.ingressApiVersion" .) "networking.k8s.io/v1" -}}
{{- end -}}

{{/*
Whether Ingress paths take a pathType, on v1 or on v1beta1 from Kubernetes 1.18: "true" or "false".
*/}}
{{- define "k8s-infra.ingressSupportsPathType" -}}
{{- or (eq (include "k8s-infra.ingressIsStable" .) "true") (and (eq (include "k8s-infra.ingressApiVersion" .) "networking.k8s.io/v1beta1") (semverCompare ">= 1.18-0" .Capabilities.KubeVersion.Version)) -}}
{{- end -}}
