{{/*
Expand the name of the chart.
*/}}
{{- define "elastic8-search.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "elastic8-search.fullname" -}}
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
Create chart name and version as used by the chart label.
*/}}
{{- define "elastic8-search.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "elastic8-search.labels" -}}
helm.sh/chart: {{ include "elastic8-search.chart" . }}
{{ include "elastic8-search.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "elastic8-search.selectorLabels" -}}
app.kubernetes.io/name: {{ include "elastic8-search.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Security, logging and tracing env for an Elasticsearch node.
Usage: include "elastic8-search.esNodeEnv" (dict "root" $ "node" .Values.environment.elasticMaster)
*/}}
{{- define "elastic8-search.esNodeEnv" -}}
{{- $root := .root -}}
{{- $node := .node -}}
- name: logger.level
  value: {{ $node.logger_level | default "INFO" | quote }}
- name: ENABLE_TRACING
  value: {{ $node.ENABLE_TRACING | default "false" | quote }}
- name: xpack.security.enabled
  value: {{ $root.Values.security.enabled | toString | quote }}
- name: xpack.security.transport.ssl.enabled
  value: {{ $root.Values.security.enabled | toString | quote }}
{{- if $root.Values.security.enabled }}
- name: ELASTIC_PASSWORD
  valueFrom:
    secretKeyRef:
      name: elasticsearch-credentials
      key: elastic-password
- name: xpack.security.transport.ssl.verification_mode
  value: "certificate"
- name: xpack.security.transport.ssl.key
  value: "certs/tls.key"
- name: xpack.security.transport.ssl.certificate
  value: "certs/tls.crt"
- name: xpack.security.transport.ssl.certificate_authorities
  value: "certs/ca.crt"
{{- end }}
{{- end }}

{{/*
Value of a key in an existing secret (base64), or empty.
Usage: include "elastic8-search.existingSecretValue" (dict "root" $ "name" "secret" "key" "k")
*/}}
{{- define "elastic8-search.existingSecretValue" -}}
{{- $s := lookup "v1" "Secret" .root.Release.Namespace .name -}}
{{- if and $s $s.data -}}
{{- index $s.data .key | default "" -}}
{{- end -}}
{{- end }}
