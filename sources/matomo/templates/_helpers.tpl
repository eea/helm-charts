{{/*
Expand the name of the chart.
*/}}
{{- define "appl.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "appl.fullname" -}}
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
Matomo public URL, with https when ingress TLS is enabled.
*/}}
{{- define "appl.url" -}}
{{- if .Values.ingress.tls }}https{{ else }}http{{ end }}://{{ .Values.matomo.hostname }}/
{{- end }}


{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "appl.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "appl.labels" -}}
helm.sh/chart: {{ include "appl.chart" . }}
{{ include "appl.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "appl.selectorLabels" -}}
app.kubernetes.io/name: {{ include "appl.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "appl.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "appl.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Pod-level hardening: no service-account token (no workload here calls the
Kubernetes API) and, with containerSecurity.enabled, the RuntimeDefault
seccomp profile. Usage:
  {{- include "appl.podSecurity" (dict "root" $ "podSecurityContext" (dict "fsGroup" 82)) | nindent 6 }}
*/}}
{{- define "appl.podSecurity" -}}
automountServiceAccountToken: false
{{- $psc := deepCopy (default (dict) .podSecurityContext) }}
{{- if .root.Values.containerSecurity.enabled }}
{{- $_ := set $psc "seccompProfile" (dict "type" "RuntimeDefault") }}
{{- end }}
{{- with $psc }}
securityContext:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}

{{/*
Container securityContext: readOnlyRootFilesystem, plus (with
containerSecurity.enabled) allowPrivilegeEscalation false and all
capabilities dropped except containerSecurity.capabilities.<caps>.
"extra" is merged on top (e.g. runAsUser). Usage:
  {{- include "appl.containerSecurityContext" (dict "root" $ "caps" "matomo") | nindent 10 }}
*/}}
{{- define "appl.containerSecurityContext" -}}
{{- $v := .root.Values }}
{{- $sc := dict "readOnlyRootFilesystem" (ne (toString $v.readOnlyRootFilesystem) "false") }}
{{- if $v.containerSecurity.enabled }}
{{- $_ := set $sc "allowPrivilegeEscalation" false }}
{{- $caps := dict "drop" (list "ALL") }}
{{- with index $v.containerSecurity.capabilities .caps }}
{{- $_ := set $caps "add" . }}
{{- end }}
{{- $_ := set $sc "capabilities" $caps }}
{{- end }}
{{- with .extra }}
{{- $sc = merge (deepCopy .) $sc }}
{{- end }}
securityContext:
  {{- toYaml $sc | nindent 2 }}
{{- end }}
