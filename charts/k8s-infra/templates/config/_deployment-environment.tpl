{{/*
Collector-config preset for global.deploymentEnvironment: the deployment.environment resource attribute.
It takes the render context and is applied with k8s-infra.config.applyPreset.
*/}}

{{/*
The resource/deployenv processor, which sets deployment.environment from DEPLOYMENT_ENVIRONMENT.
*/}}
{{- define "k8s-infra.config.deploymentEnvironment" -}}
processors:
  resource/deployenv:
    attributes:
    - key: deployment.environment
      value: ${env:DEPLOYMENT_ENVIRONMENT}
      action: insert
{{- end }}
