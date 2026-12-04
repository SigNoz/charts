{{/*
The one helper the collector configs use to apply a preset; otelAgent.config and otelDeployment.config
call it once per enabled preset. The preset bodies live in the other files of this directory.
*/}}

{{/*
The collector config with a preset merged in and the preset's component added to some pipelines.
Takes: context, config, preset (the define that renders it), and optionally field (receivers,
processors or exporters), component, append and prepend (lists of pipeline names).
*/}}
{{- define "k8s-infra.config.applyPreset" -}}
{{- /* Render the preset, then lay the config over it, so anything set in the config wins. */}}
{{- $config := mustMergeOverwrite (include .preset .context | fromYaml) .config }}
{{- /* Add the component last to the "append" pipelines and first to the "prepend" ones. */}}
{{- /* A pipeline the config does not have is skipped; uniq keeps a component from being listed twice. */}}
{{- $field := .field }}
{{- $component := .component }}
{{- range $pipelineName := .append }}
{{- with index $config.service.pipelines $pipelineName }}
{{- $_ := set . $field (append (index . $field) $component | uniq) }}
{{- end }}
{{- end }}
{{- range $pipelineName := .prepend }}
{{- with index $config.service.pipelines $pipelineName }}
{{- $_ := set . $field (prepend (index . $field) $component | uniq) }}
{{- end }}
{{- end }}
{{- $config | toYaml }}
{{- end }}
