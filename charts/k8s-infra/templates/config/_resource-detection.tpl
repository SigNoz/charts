{{/*
Collector-config presets for presets.resourceDetection: the resourcedetection processor, one variant
for the agent and one for the deployment. Each takes the render context.
*/}}

{{/*
The agent's resourcedetection processor: the cloud's detectors, then k8snode, env and system.
*/}}
{{- define "k8s-infra.config.resourceDetectionAgent" -}}
processors:
  resourcedetection:
    # detectors: include ec2/eks for AWS, gcp for GCP and azure/aks for Azure
    # env detector included below adds custom labels using OTEL_RESOURCE_ATTRIBUTES envvar (set envResourceAttributes value)
    detectors:
      {{- if eq "aws" .Values.global.cloud }}
      - eks
      - ec2
      {{- end }}
      {{- if hasPrefix "gcp" .Values.global.cloud }}
      - gcp
      {{- end }}
      {{- if eq "azure" .Values.global.cloud }}
      - azure
      {{- end }}
      - k8snode
      - env
      - system
    k8snode:
      node_from_env_var: K8S_NODE_NAME
      auth_type: serviceAccount
    timeout: {{ .Values.presets.resourceDetection.timeout }}
    override: {{ .Values.presets.resourceDetection.override }}
    system:
      resource_attributes:
        host.name:
          enabled: false
        host.id:
          enabled: false
        os.type:
          enabled: true
{{- end }}

{{/*
The deployment's resourcedetection processor: the cloud's detectors and env, without host attributes.
*/}}
{{- define "k8s-infra.config.resourceDetectionDeployment" -}}
processors:
  resourcedetection:
    # detectors: include ec2/eks for AWS, gcp for GCP and azure/aks for Azure
    # env detector included below adds custom labels using OTEL_RESOURCE_ATTRIBUTES envvar (set envResourceAttributes value)
    detectors:
      {{- if eq "aws" .Values.global.cloud }}
      - eks
      - ec2
      {{- end }}
      {{- if hasPrefix "gcp" .Values.global.cloud }}
      - gcp
      {{- end }}
      {{- if eq "azure" .Values.global.cloud }}
      - azure
      {{- end }}
      - env
    timeout: {{ .Values.presets.resourceDetection.timeout }}
    override: {{ .Values.presets.resourceDetection.override }}
    {{- if eq "aws" .Values.global.cloud }}
    ec2:
      resource_attributes:
        host.name:
          enabled: false
        host.id:
          enabled: false
        host.image.id:
          enabled: false
        host.type:
          enabled: false
    {{- end}}
    {{- if hasPrefix "gcp" .Values.global.cloud }}
    gcp:
      resource_attributes:
        host.name:
          enabled: false
        host.id:
          enabled: false
        host.type:
          enabled: false
        gcp.gce.instance.name:
          enabled: false
        gcp.gce.instance.hostname:
          enabled: false
    {{- end}}
    {{- if eq "azure" .Values.global.cloud }}
    azure:
      resource_attributes:
        host.name:
          enabled: false
        host.id:
          enabled: false
        azure.vm.name:
          enabled: false
        azure.vm.size:
          enabled: false
        azure.vm.scaleset.name:
          enabled: false
        azure.resourcegroup.name:
          enabled: false
    {{- end}}
{{- end }}
