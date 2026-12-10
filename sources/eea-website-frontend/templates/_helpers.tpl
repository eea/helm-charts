{{- define "appl.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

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

{{- define "appl.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "appl.labels" -}}
helm.sh/chart: {{ include "appl.chart" . }}
{{ include "appl.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "appl.selectorLabels" -}}
app.kubernetes.io/name: {{ include "appl.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "appl.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "appl.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{- define "appl.envSecretName" -}}
{{- if .Values.existingSecret -}}
{{- .Values.existingSecret -}}
{{- else -}}
{{- printf "%s-secrets" .Release.Name -}}
{{- end -}}
{{- end }}

{{- define "appl.ragSecretName" -}}
{{- if .Values.ragFactsCheck.existingSecret -}}
{{- .Values.ragFactsCheck.existingSecret -}}
{{- else -}}
{{- printf "%s-rag-facts-check-secrets" .Release.Name -}}
{{- end -}}
{{- end }}

{{- define "appl.hasBasicAuth" -}}
{{- if or .Values.nginx.basicAuth.existingSecret (and .Values.nginx.basicAuth.username .Values.nginx.basicAuth.password) -}}
true
{{- end -}}
{{- end }}

{{- define "appl.basicAuthSecretName" -}}
{{- if .Values.nginx.basicAuth.existingSecret -}}
{{- .Values.nginx.basicAuth.existingSecret -}}
{{- else -}}
{{- printf "%s-basic-auth" (include "appl.fullname" .) -}}
{{- end -}}
{{- end }}

{{- define "appl.basicAuth" -}}
{{- if include "appl.hasBasicAuth" . }}
        auth_basic "Restricted Area";
        auth_basic_user_file /etc/nginx/auth/.htpasswd;
{{- end }}
{{- end }}

{{- define "appl.releaseNotesEnabled" -}}
{{- if and .Values.releaseNotes.enabled (.Files.Get "release-notes/MANIFEST.json") -}}
true
{{- end -}}
{{- end }}
