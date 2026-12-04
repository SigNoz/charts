{{/*
Collector-config preset for presets.prometheus: scraping pods that carry the scrape annotations.
It takes the render context and is applied with k8s-infra.config.applyPreset.
*/}}

{{/*
The prometheus/scraper receiver: the signoz-scraper job, then any scrapeConfigs as written.
*/}}
{{- define "k8s-infra.config.prometheus" -}}
{{- /* Prometheus meta labels spell an annotation name lowercase, with every character outside a-z, 0-9 and _ as _. */}}
{{- $annotationsPrefix := regexReplaceAll "[^a-z0-9_]" (lower .Values.presets.prometheus.annotationsPrefix) "_" }}
receivers:
  prometheus/scraper:
    config:
      scrape_configs:
        {{- if .Values.presets.prometheus.enabled }}
        - job_name: "signoz-scraper"
          scrape_interval: {{ .Values.presets.prometheus.scrapeInterval }}
          kubernetes_sd_configs:
            - role: pod
              {{- if or .Values.presets.prometheus.namespaceScoped (len .Values.presets.prometheus.namespaces) }}
              namespaces:
                {{- if .Values.presets.prometheus.namespaceScoped }}
                own_namespace: true
                {{- end }}
                {{- if .Values.presets.prometheus.namespaces }}
                names: {{ toYaml .Values.presets.prometheus.namespaces | nindent 16 }}
                {{- end }}
              {{- end }}
          relabel_configs:
            - source_labels: [__meta_kubernetes_pod_annotation_{{ $annotationsPrefix }}_scrape]
              action: keep
              regex: true
            - source_labels: [__meta_kubernetes_pod_annotation_{{ $annotationsPrefix }}_path]
              action: replace
              target_label: __metrics_path__
              regex: (.+)
            - source_labels: [__meta_kubernetes_pod_ip, __meta_kubernetes_pod_annotation_{{ $annotationsPrefix }}_port]
              action: replace
              separator: ":"
              target_label: __address__
            - target_label: job_name
              replacement: signoz-scraper
            {{- if .Values.presets.prometheus.includePodLabel }}
            - action: labelmap
              regex: __meta_kubernetes_pod_label_(.+)
            {{- end }}
            - source_labels: [__meta_kubernetes_pod_label_app_kubernetes_io_name]
              action: replace
              target_label: signoz_k8s_name
            - source_labels: [__meta_kubernetes_pod_label_app_kubernetes_io_instance]
              action: replace
              target_label: signoz_k8s_instance
            - source_labels: [__meta_kubernetes_pod_label_app_kubernetes_io_component]
              action: replace
              target_label: signoz_k8s_component
            - source_labels: [__meta_kubernetes_namespace]
              action: replace
              target_label: k8s_namespace_name
            - source_labels: [__meta_kubernetes_pod_name]
              action: replace
              target_label: k8s_pod_name
            - source_labels: [__meta_kubernetes_pod_uid]
              action: replace
              target_label: k8s_pod_uid
            {{- if .Values.presets.prometheus.includeContainerName }}
            - source_labels: [__meta_kubernetes_pod_container_name]
              action: replace
              target_label: k8s_container_name
            - source_labels: [__meta_kubernetes_pod_container_name]
              regex: (.+)-init
              action: drop
            {{- end }}
            - source_labels: [__meta_kubernetes_pod_node_name]
              action: replace
              target_label: k8s_node_name
            - source_labels: [__meta_kubernetes_pod_ready]
              action: replace
              target_label: k8s_pod_ready
            - source_labels: [__meta_kubernetes_pod_phase]
              action: replace
              target_label: k8s_pod_phase
        {{- end }}
      {{- if .Values.presets.prometheus.scrapeConfigs }}
        {{- toYaml .Values.presets.prometheus.scrapeConfigs | nindent 8 }}
      {{- end }}
{{- end }}
