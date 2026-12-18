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
Nginx snippet blocking Zope-acquired objects (Plone security fix 20261110, RCE).
Zope acquisition makes portal_modifier reachable at any depth, so the pattern is
matched anywhere in the path. nginx matches against the decoded, normalised $uri,
so percent-encoded variants (/%70ortal_modifier) are blocked as well.
*/}}
{{- define "appl.blockSnippet" -}}
{{- range $i, $path := .Values.ingress.blockedPaths }}
{{- if $i }}{{ "\n" }}{{ end -}}
if ($uri ~* "{{ $path }}") { return 403; }
{{- end }}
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

{{- define "appl.envSecretName" -}}
{{- if .Values.existingSecret -}}
{{- .Values.existingSecret -}}
{{- else -}}
{{- printf "%s-secrets" .Release.Name -}}
{{- end -}}
{{- end }}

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
      "VARNISH_BACKEND" (default "backend-plone" .Values.varnish.backend)
      "VARNISH_BACKEND_PORT" (printf "%v" (default 8080 .Values.varnish.port))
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

{{/*
Checksum of only the data of a rendered ConfigMap/Secret template, so that
chart version bumps (which change labels) do not restart pods.
Usage: include "appl.dataChecksum" (dict "root" $ "file" "/varnish-configmap.yaml")
*/}}
{{- define "appl.dataChecksum" -}}
{{- $doc := include (print .root.Template.BasePath .file) .root | fromYaml | default dict -}}
{{- pick $doc "data" "stringData" "binaryData" | toJson | sha256sum -}}
{{- end }}

{{/*
Name of the Secret holding the htpasswd "auth" key for /admin basic auth.
*/}}
{{- define "appl.basicAuthSecretName" -}}
{{- if .Values.ingress.basicAuth.existingSecret -}}
{{- .Values.ingress.basicAuth.existingSecret -}}
{{- else -}}
{{- printf "%s-basic-auth" (include "appl.fullname" .) -}}
{{- end -}}
{{- end }}
