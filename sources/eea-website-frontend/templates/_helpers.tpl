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

{{/*
Resolves a Varnish environment value while preserving explicit boolean false values.
*/}}
{{- define "appl.varnishEnvVal" -}}
{{- $env := .env -}}
{{- $key := .key -}}
{{- $fallback := .fallback -}}
{{- if and (hasKey $env $key) (not (kindIs "invalid" (get $env $key))) (ne (toString (get $env $key)) "") -}}
{{- get $env $key | toString -}}
{{- else -}}
{{- $fallback -}}
{{- end -}}
{{- end }}

{{/*
Renders files/varnish/default.vcl with <VARNISH_*> placeholders substituted from values so varnishd runs non-root with a read-only root filesystem.
*/}}
{{- define "appl.varnishVcl" -}}
{{- $env := default dict .Values.varnish.environment -}}
{{- $vcl := .Files.Get "files/varnish/default.vcl" -}}
{{- if and (hasKey $env "VARNISH_CFG_CONTENT") (not (kindIs "invalid" (get $env "VARNISH_CFG_CONTENT"))) (ne (toString (get $env "VARNISH_CFG_CONTENT")) "") -}}
{{- $vcl = toString (get $env "VARNISH_CFG_CONTENT") -}}
{{- end -}}
{{- if not $vcl -}}
{{- fail "files/varnish/default.vcl is missing" -}}
{{- end -}}
{{- $subs := dict
      "VARNISH_BACKEND" (default "frontend-volto" .Values.varnish.backend)
      "VARNISH_BACKEND_PORT" (printf "%v" (default 3000 .Values.varnish.port))
      "VARNISH_DNS_TTL" (include "appl.varnishEnvVal" (dict "env" $env "key" "VARNISH_DNS_TTL" "fallback" "20s"))
      "VARNISH_BERESP_TTL" (include "appl.varnishEnvVal" (dict "env" $env "key" "VARNISH_BERESP_TTL" "fallback" "60s"))
      "VARNISH_BERESP_GRACE" (include "appl.varnishEnvVal" (dict "env" $env "key" "VARNISH_BERESP_GRACE" "fallback" "120s"))
      "VARNISH_BERESP_KEEP" (include "appl.varnishEnvVal" (dict "env" $env "key" "VARNISH_BERESP_KEEP" "fallback" "120s"))
      "VARNISH_STATIC_TTL" (include "appl.varnishEnvVal" (dict "env" $env "key" "VARNISH_STATIC_TTL" "fallback" "1d"))
      "VARNISH_GZIP_ENABLED" (include "appl.varnishEnvVal" (dict "env" $env "key" "VARNISH_GZIP_ENABLED" "fallback" "false"))
      "VARNISH_GZIP_JSON_ENABLED" (include "appl.varnishEnvVal" (dict "env" $env "key" "VARNISH_GZIP_JSON_ENABLED" "fallback" "false"))
      "VARNISH_CLEAR_OTHER_COOKIES" (include "appl.varnishEnvVal" (dict "env" $env "key" "VARNISH_CLEAR_OTHER_COOKIES" "fallback" "true"))
-}}
{{- range $k, $v := $subs }}
{{- $vcl = replace (printf "<%s>" $k) ($v | toString) $vcl }}
{{- end }}
{{- $left := (regexFindAll "<VARNISH_[A-Z0-9_]+>" $vcl -1 | uniq | join ", ") -}}
{{- if $left -}}
{{- fail (printf "varnish VCL has unresolved placeholders: %s" $left) -}}
{{- end -}}
{{- $vcl -}}
{{- end }}
