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

{{- define "appl.blockSnippet" -}}
{{- range .Values.ingress.blockedPaths -}}
if ($uri ~ "{{ . }}") { return 403; }
{{- end }}
{{- end }}

{{- define "appl.securityHeadersSnippet" -}}
more_clear_headers 'Server' 'X-Powered-By' 'X-Backend-Name' 'X-Backend' 'Via' 'X-Varnish' 'X-Varnish-Caching-Rule-Id' 'X-Varnish-Header-Set-Id' 'X-Cacheable' 'X-Cache-Stream' 'x-url' 'grace';
more_set_headers
  'Strict-Transport-Security: max-age=31536000; includeSubDomains; preload'
  'X-Content-Type-Options: nosniff'
  'Referrer-Policy: strict-origin-when-cross-origin'
  'Permissions-Policy: accelerometer=(), autoplay=(), camera=(), encrypted-media=(), fullscreen=(self), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), midi=(), payment=(), picture-in-picture=(), usb=()';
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

{{- define "appl.basicAuthSecretName" -}}
{{- if .Values.nginx.basicAuth.existingSecret -}}
{{- .Values.nginx.basicAuth.existingSecret -}}
{{- else -}}
{{- printf "%s-basic-auth" (include "appl.fullname" .) -}}
{{- end -}}
{{- end }}
