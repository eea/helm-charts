{{/*
Define RabbitMQ host with namespace
*/}}
{{- define "rabbit.hostname" -}}
{{- if .Values.rabbitNS }}
{{- printf "%s.%s.svc.cluster.local" .Values.rabbitHost .Values.rabbitNS }}
{{- else }}
{{- .Values.rabbitHost }}
{{- end }}
{{- end }}

{{/*
The Secret with the broker URL and the deployments' credentials
*/}}
{{- define "appl.secretName" -}}
{{- printf "%s-credentials" (include "appl.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
A worker's deployment credentials; call with (dict "root" $ "worker" $worker)
*/}}
{{- define "worker.credentials" -}}
{{- $secret := include "appl.secretName" .root }}
{{- range $cred := .worker.credentials }}
{{- if not (hasKey ($.root.Values.secrets | default dict) $cred.deployment) }}
{{- fail (printf "worker %s: credentials deployment %q has no entry in secrets" $.worker.name $cred.deployment) }}
{{- end }}
- name: {{ $cred.envPrefix }}_{{ $cred.envName }}_USER
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: {{ $cred.deployment }}-user
- name: {{ $cred.envPrefix }}_{{ $cred.envName }}_PASS
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: {{ $cred.deployment }}-pass
{{- end }}
{{- end }}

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
