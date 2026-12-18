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
{{- end -}}{{- /*
cca-frontend.ingressClassicToolGuard

Host-wide edge guards for Plone/Zope management tools, applied as an
ingress-nginx configuration-snippet on the cca ingress (path /).

The 2026-12-15 Plone security hotfix (Products.PloneHotfix20261215) fixed four
advisories, three of which are about portal tools being publishable to anonymous
visitors:

  GHSA-h88x-9c9j-f6mv  plone_utils deleteObjectsByPaths / renameObjectsByPaths
  GHSA-qxgj-7v34-qg7f  portal_modifier and portal_purgepolicy methods
  GHSA-6647-rh6j-733p  portal_diff.setDiffField (sandbox escape -> RCE)

The backend runs Plone 6.1.7, one of the fixed releases, so this block is the
belt, not the braces. The braces are that the code is patched (declareProtected
/ zpublish(False)) and that no public route reaches classic Plone traversal at
all. What this adds is a 403 that does not depend on any of that staying true.

It is the same rule set the EEA infrastructure team applied to insitu-backend
6.82.0 and to CLMS in taskman #311988 / #311987, and it is mirrored verbatim in
nginx-configmap.yaml (our own front nginx) and in
cca-backend/templates/_ingress-common.tpl (the cca-api, cca-images,
cca-redirects and cca-vibriomap ingresses, which reach backend-varnish without
passing through this nginx). Keeping all three textually identical is what makes
the effective configuration reviewable as one thing.

Why a configuration-snippet and not a server-snippet: all six ingresses on
climate-adapt.eea.europa.eu share one nginx server block, and competing
server-snippet annotations for a single host silently drop all but one - that is
what lost CLMS its CDSE snippet in #311987. configuration-snippet is per
location, has no such collision, and is the pattern this chart already ships.

Checked against the live catalog on 2026-12-18: no content in Climate-ADAPT has
an id of maintenance, sentry, manage, manage_content, controlpanel,
control-panel, control_panel or admin, and no path exists under /admin or
/maintenance, so none of these can produce a false 403 on public content.

ONE DELIBERATE DEVIATION FROM THE HOUSE RULE. The reference snippet matches
(^|/)(@@)?[^/]*control[-_]?panel(/|$) - the @@ is optional. Here it is required:
(^|/)@@[^/]*control[-_]?panel(/|$). Volto's own control panel is a frontend SPA
route at /controlpanel, and on Climate-ADAPT it is live: /en/controlpanel,
/en/controlpanel/security and /en/controlpanel/types all answer 200 today.
Making @@ optional 403s the editors' control panel. Verified on 2026-12-18 that
this has already happened to CLMS - land.copernicus.eu/en/controlpanel now
returns 403 after the snippet landed in #311987. Plone's control-panel views are
always @@x-controlpanel browser views, so requiring @@ loses nothing on the
backend side. Raise it on #311987.

/_admin and /admin are deliberately NOT here. They are 404 in nginx-configmap.yaml
(a path that is not served should look missing) and the cca ingress has no
reason to answer them with a different code.
*/}}
{{- define "cca-frontend.ingressClassicToolGuard" -}}
if ($uri ~* "(portal_modifier|portal_purgepolicy|portal_diff)") {
  return 403;
}
if ($uri ~* "(^|/)(portal_setup|acl_users)(/|$)") {
  return 403;
}
if ($uri ~* "(^|/)manage(_[^/]*)?(/|$)") {
  return 403;
}
if ($uri ~* "(^|/)@@[^/]*control[-_]?panel(/|$)") {
  return 403;
}
if ($uri ~* "(^|/)(@@)?maintenance(/|$)") {
  return 403;
}
if ($uri ~* "(^|/)(@@)?manage-[^/]+(/|$)") {
  return 403;
}
if ($uri ~* "(^|/)@{0,2}sentry(/|$)") {
  return 403;
}
{{- end -}}

{{- /*
cca-frontend.ingressAnnotationsWithoutSnippet

Render .Values.ingress.annotations except configuration-snippet. ingress.yaml
now sets that key itself, so appending the values verbatim underneath it would
produce a duplicate YAML key whose last entry silently deletes the guards.

The values-level snippet is not dropped - it is merged into the same block by
ingressValuesSnippet below. This matters in production: the deployed cca
release carries a configuration-snippet in values that 301s /[a-z]{2}/mission to
the mission portal. Omitting it would have taken that redirect down.
admin-ingress.yaml omits the key this way (e16a8cda0) because it builds its own
rewrite and has no values-level snippet to preserve.
*/}}
{{- define "cca-frontend.ingressAnnotationsWithoutSnippet" -}}
{{- $omitted := omit (default dict .Values.ingress.annotations) "nginx.ingress.kubernetes.io/configuration-snippet" -}}
{{- with $omitted }}
{{- toYaml . }}
{{- end }}
{{- end -}}

{{- /*
cca-frontend.ingressValuesSnippet

The configuration-snippet carried by .Values.ingress.annotations, if any.

Appended after the tool guards so both live in the single configuration-snippet
key an ingress allows. Guards first: a 403 must win over a values-level 301.
*/}}
{{- define "cca-frontend.ingressValuesSnippet" -}}
{{- $ann := default dict .Values.ingress.annotations -}}
{{- index $ann "nginx.ingress.kubernetes.io/configuration-snippet" | default "" -}}
{{- end -}}
