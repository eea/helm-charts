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
Block public access to classic Plone and Zope administration paths.
Match the normalised URI at server level before any location rewrites.
Portal tools may be reached at any depth through Zope acquisition.
*/}}
{{- define "appl.blockAdministrativePaths" -}}
if ($uri ~* "(portal_modifier|portal_purgepolicy|portal_diff)") { return 403; }
if ($uri ~* "(^|/)portal_setup(/|$)") { return 403; }
# Allow the exact public OIDC login, callback and logout paths through the acl_users block.
if ($uri ~* "^(?!(?-i:/api/acl_users/oidc/(login|callback|logout))$).*/acl_users(/|$)") { return 403; }
if ($uri ~* "(^|/)manage(_[^/]*)?(/|$)") { return 403; }
if ($uri ~* "(^|/)(@@)?[^/]*control[-_]?panel(/|$)") { return 403; }
if ($uri ~* "(^|/)(@@)?maintenance(/|$)") { return 403; }
if ($uri ~* "(^|/)(@@)?manage-[^/]+(/|$)") { return 403; }
if ($uri ~* "(^|/)@{0,2}sentry(/|$)") { return 403; }
if ($uri ~* "^/admin") { return 403; }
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

{{- define "clms-frontend.varnishVcl" -}}
{{- $vcl := .Files.Get "files/varnish/default.vcl" -}}
{{- if not $vcl }}
{{- fail "files/varnish/default.vcl is missing - the chart must ship the VCL it renders" }}
{{- end }}
{{- $env := (or .Values.varnish.environment (dict)) -}}
{{- $subs := dict
      "VARNISH_BACKEND" (default .Values.varnish.backend (get $env "VARNISH_BACKEND"))
      "VARNISH_BACKEND_PORT" (default .Values.varnish.port (get $env "VARNISH_BACKEND_PORT"))
      "VARNISH_DNS_TTL" (default "20s" (get $env "VARNISH_DNS_TTL"))
      "VARNISH_BERESP_TTL" (default "60s" (get $env "VARNISH_BERESP_TTL"))
      "VARNISH_BERESP_GRACE" (default "120s" (get $env "VARNISH_BERESP_GRACE"))
      "VARNISH_BERESP_KEEP" (default "120s" (get $env "VARNISH_BERESP_KEEP"))
      "VARNISH_STATIC_TTL" (default "1d" (get $env "VARNISH_STATIC_TTL"))
      "VARNISH_GZIP_ENABLED" (default "false" (get $env "VARNISH_GZIP_ENABLED"))
      "VARNISH_GZIP_JSON_ENABLED" (default "false" (get $env "VARNISH_GZIP_JSON_ENABLED"))
      "VARNISH_CLEAR_OTHER_COOKIES" (default "true" (get $env "VARNISH_CLEAR_OTHER_COOKIES"))
-}}
{{- range $k, $v := $subs }}
{{- $vcl = replace (printf "<%s>" $k) ($v | toString) $vcl }}
{{- end }}
{{- $left := (regexFindAll "<VARNISH_[A-Z_]+>" $vcl -1 | uniq | join ", ") -}}
{{- if $left }}
{{- fail (printf "varnish VCL would ship with unresolved placeholders: %s" $left) }}
{{- end }}
{{- $vcl -}}
{{- end }}

{{- define "clms-frontend.secretEnvironment" -}}
{{- range $key := .workload.secretKeys | default list | uniq -}}
{{- if has $key $.reserved -}}
{{- fail (printf "cannot configure chart-managed environment variable %s as a secret key" $key) -}}
{{- end }}
- name: {{ $key }}
  valueFrom:
    secretKeyRef:
      name: {{ required "existingSecret is required when secretKeys are set" $.workload.existingSecret | quote }}
      key: {{ $key | quote }}
{{- end }}
{{- end }}
