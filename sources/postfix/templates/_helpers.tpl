{{/*
Expand the name of the chart.
*/}}
{{- define "postfix.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "postfix.fullname" -}}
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
{{- define "postfix.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "postfix.labels" -}}
helm.sh/chart: {{ include "postfix.chart" . }}
{{ include "postfix.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "postfix.selectorLabels" -}}
app.kubernetes.io/name: {{ include "postfix.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "postfix.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "postfix.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Name of the chart-managed Secret for SMTP or Mailpit credentials.
*/}}
{{- define "postfix.secretName" -}}
{{- printf "%s-secret" (include "postfix.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Returns "true" when the chart should render its managed Secret.
*/}}
{{- define "postfix.hasChartSecret" -}}
{{- if and (not .Values.dryrun) (not .Values.mtpPassExistingSecret) .Values.mtpPass -}}
true
{{- else if and .Values.dryrun (not .Values.mailtrap.existingSecret) .Values.mailtrap.mtUser .Values.mailtrap.mtPasswd -}}
true
{{- end -}}
{{- end }}

{{/*
Normalizes legacy tcpSocket.port: 25 probes saved in existing releases to the named "smtp" port.
*/}}
{{- define "postfix.normalizeProbe" -}}
{{- $probe := deepCopy . -}}
{{- if and (hasKey $probe "tcpSocket") (kindIs "map" $probe.tcpSocket) (hasKey $probe.tcpSocket "port") -}}
{{- if eq (toString $probe.tcpSocket.port) "25" -}}
{{- $_ := set $probe.tcpSocket "port" "smtp" -}}
{{- end -}}
{{- end -}}
{{- toYaml $probe -}}
{{- end }}
