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
Create a release-specific name for component-scoped resources.
*/}}
{{- define "cca-frontend.componentName" -}}
{{- printf "%s-%s" (include "appl.fullname" .root) .component | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/*
Resolve the release version used in frontend release-related env vars.
*/}}
{{- define "cca-frontend.releaseVersion" -}}
{{- if .Values.releaseVersion -}}
{{- .Values.releaseVersion -}}
{{- else -}}
{{- .Chart.AppVersion -}}
{{- end -}}
{{- end }}

{{/*
Resolve the public URL used by Volto and generated robots.txt.
*/}}
{{- define "cca-frontend.publicURL" -}}
{{- if .Values.volto.environment.RAZZLE_PUBLIC_URL -}}
{{- .Values.volto.environment.RAZZLE_PUBLIC_URL -}}
{{- else -}}
{{- printf "%s://%s" (.Values.volto.publicScheme | default "https") .Values.volto.hostname -}}
{{- end -}}
{{- end }}

{{/*
Resolve the backend path used by VirtualHostBase rewrites.
*/}}
{{- define "cca-frontend.virtualHostRoot" -}}
{{- .Values.backend.virtualHostRoot | default "cca" | trimPrefix "/" | trimSuffix "/" -}}
{{- end }}

{{/*
Default robots.txt content, generated from the public URL when not overridden.
*/}}
{{- define "cca-frontend.robotsTxt" -}}
{{- if .Values.volto.environment.VOLTO_ROBOTSTXT -}}
{{- .Values.volto.environment.VOLTO_ROBOTSTXT -}}
{{- else -}}
Sitemap: {{ include "cca-frontend.publicURL" . }}/sitemap-index.xml
User-agent: *
Disallow: /sandbox
Disallow: /en/sandbox
Disallow: /admin
Disallow: /sitemap-utils
Disallow: /contact-footer
Disallow: /en/observatory/metadata/
Disallow: /de/observatory/metadata/
Disallow: /fr/observatory/metadata/
Disallow: /es/observatory/metadata/
Disallow: /it/observatory/metadata/
Disallow: /pl/observatory/metadata/
Disallow: /@@multilingual-selector
Disallow: /*/observatory/metadata/
Disallow: /*/sandbox
{{- end -}}
{{- end }}

{{/*
Render an image reference from an image values block, honouring an optional
`digest`. A digest is what makes a tag meaningful: `latest` plus a digest is a
frozen image, `latest` alone is whatever the registry happens to serve on the
day a node pulls.
*/}}
{{- define "appl.imageRef" -}}
{{- $i := . -}}
{{ printf "%s:%s" $i.repository $i.tag }}{{- with $i.digest }}@{{ . }}{{- end -}}
{{- end -}}

{{/*
Render the Varnish VCL (see the same helper in cca-backend for the rationale).

The image ships a default.vcl full of <VARNISH_*> placeholders and fills them in
at start-up with /update_vcl_from_env.sh, a `sed -i` over /etc/varnish. That
start-up rewrite is the only reason this container needs root. Rendering the VCL
here makes it a reviewable artifact and lets varnishd run as uid 1000 with a
read-only root. The defaults are the image's own ENV values, so the rendered VCL
matches what production runs today.
*/}}
{{- define "cca-frontend.varnishVcl" -}}
{{- $vcl := .Files.Get "files/varnish/default.vcl" -}}
{{- if not $vcl }}
{{- fail "files/varnish/default.vcl is missing - the chart must ship the VCL it renders" }}
{{- end }}
{{- $env := (or .Values.varnish.environment (dict)) -}}
{{- $subs := dict
      "VARNISH_BACKEND" (default "frontend-volto" .Values.varnish.backend)
      "VARNISH_BACKEND_PORT" (printf "%v" (default 3000 .Values.varnish.port))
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
{{- /*
appl.configChecksum hashes the *data* of a rendered ConfigMap, not the whole
manifest.

The usual form - `include ".../configmap.yaml" . | sha256sum` - hashes every
byte the template emits, including the `helm.sh/chart: <name>-<version>` label
that `appl.labels` adds. So the annotation changes on every chart release, and
every release restarts the pods that mount the ConfigMap even when the
configuration is byte-identical. That cost a needless nginx + varnish restart
on each cca release.

Hashing the parsed data block instead means the annotation moves only when the
configuration does. It also stops YAML comments inside the data block from
causing restarts, since comments are not part of the parsed data.
*/}}
{{- define "appl.configChecksum" -}}
{{- (. | fromYaml).data | default dict | toYaml | sha256sum -}}
{{- end -}}