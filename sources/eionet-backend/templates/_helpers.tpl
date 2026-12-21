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

{{/*
Image reference
*/}}
{{- define "appl.image" -}}
{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}
{{- end }}

{{/*
Name of the Secret with the secretEnvKeys
*/}}
{{- define "appl.envSecretName" -}}
{{- if .Values.existingSecret -}}
{{- .Values.existingSecret -}}
{{- else -}}
{{- printf "%s-secrets" .Release.Name -}}
{{- end -}}
{{- end }}

{{/*
ZEO server address (service name and port)
*/}}
{{- define "appl.zeoAddress" -}}
{{ .Release.Name }}-zeo:{{ .Values.zeo.port }}
{{- end }}

{{/*
nginx rules refusing ingress.blockedPaths (and XML-RPC) for the whole host
*/}}
{{- define "appl.blockSnippet" -}}
{{- range $i, $path := .Values.ingress.blockedPaths }}
{{- if $i }}{{ "\n" }}{{ end -}}
if ($uri ~* "{{ $path }}") { return 403; }
{{- end }}
{{- if .Values.ingress.blockXmlRpc }}
# XML-RPC (POST with an XML body) is not used by the site.
if ($content_type ~* "^(text|application)/xml") { return 403; }
{{- end }}
{{- end }}

{{/*
Security response headers, and no headers revealing the server software
(same as the other EEA Plone backends)
*/}}
{{- define "appl.securityHeadersSnippet" -}}
more_clear_headers 'Server' 'X-Powered-By' 'X-Backend-Name' 'X-Backend' 'Via' 'X-Varnish' 'X-Varnish-Caching-Rule-Id' 'X-Varnish-Header-Set-Id' 'X-Cacheable' 'X-Cache-Stream' 'x-url' 'grace';
more_set_headers
  'Strict-Transport-Security: max-age=31536000; includeSubDomains; preload'
  'X-Content-Type-Options: nosniff'
  'X-Frame-Options: SAMEORIGIN'
  'Referrer-Policy: strict-origin-when-cross-origin'
  'Permissions-Policy: accelerometer=(), autoplay=(), camera=(), encrypted-media=(), fullscreen=(self), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), midi=(), payment=(), picture-in-picture=(), usb=()';
{{- end }}

{{/*
Environment shared by Plone and the cron jobs: ZEO client, writable paths for
a read-only root filesystem, the Secret-backed keys and plone.environment
*/}}
{{- define "appl.ploneEnv" -}}
{{- $secretName := include "appl.envSecretName" . }}
{{- $secretKeys := .Values.secretEnvKeys | default list }}
- name: ZEO_ADDRESS
  value: "{{ include "appl.zeoAddress" . }}"
- name: ZEO_SHARED_BLOB_DIR
  value: "on"
- name: HOME
  value: "/tmp"
- name: TMPDIR
  value: "/tmp"
- name: CHAMELEON_CACHE
  value: "/tmp"
- name: PYTHONDONTWRITEBYTECODE
  value: "1"
# The root filesystem is read-only: do not compile .mo files at runtime
- name: zope_i18n_compile_mo_files
  value: ""
- name: SERVER_NAME
  value: "{{ .Values.plone.hostname }}"
- name: SENTRY_SITE
  value: "{{ .Values.plone.hostname }}"
- name: GRAYLOG_FACILITY
  value: "{{ .Values.plone.hostname }}"
- name: BACKEND_VERSION
  value: "{{ .Values.image.tag | default .Chart.AppVersion }}"
- name: SENTRY_RELEASE
  value: "{{ .Values.image.tag | default .Chart.AppVersion }}"
- name: TZ
  value: "{{ .Values.timezone }}"
{{- range $key := $secretKeys }}
{{- if or $.Values.existingSecret (index ($.Values.plone.environment | default dict) $key) }}
- name: {{ $key }}
  valueFrom:
    secretKeyRef:
      name: {{ $secretName }}
      key: {{ $key }}
      {{- if $.Values.existingSecret }}
      optional: true
      {{- end }}
{{- end }}
{{- end }}
{{- range $key, $value := .Values.plone.environment }}
{{- if and ($value) (not (has $key $secretKeys)) }}
- name: {{ $key }}
  value: {{ $value | quote }}
{{- end }}
{{- end }}
{{- end }}
