{{/*
Common ingress configuration snippet shared by CCA backend routes migrated from Apache.
*/}}
{{- define "cca-backend.ingressCommonConfigurationSnippet" -}}
proxy_set_header X-Forwarded-Host {{ .Values.plone.hostname }};
proxy_set_header X-Forwarded-Proto https;
proxy_set_header X-Forwarded-Port 443;
{{- end }}

{{/*
Edge guards for Plone/Zope management tools.

The 2026-12-15 Plone security hotfix (Products.PloneHotfix20261215) fixed four
advisories, three of which are about portal tools being publishable to anonymous
visitors:

  GHSA-h88x-9c9j-f6mv  plone_utils deleteObjectsByPaths / renameObjectsByPaths
  GHSA-qxgj-7v34-qg7f  portal_modifier and portal_purgepolicy methods
  GHSA-6647-rh6j-733p  portal_diff.setDiffField (sandbox escape -> RCE)

The backend runs Plone 6.1.7, one of the fixed releases, so this block is the
belt, not the braces. The braces are that the code is patched (declareProtected
/ zpublish(False)) and that no public route reaches classic Plone traversal at
all: /_admin is denied, and the ++api++ wrapper rejects anything that is not
IContentish or IService, which is why portal_setup, acl_users and manage_main
already 404.

What this adds is a 403 that does not depend on any of that staying true. It is
the same rule set the EEA infrastructure team applied to insitu-backend 6.82.0
and to CLMS in taskman #311988 / #311987, so the Plone stacks in the agency now
present one reviewable pattern.

The cca-* ingresses talk to the backend varnish directly, bypassing the
frontend nginx (which carries an equivalent guard in its own config), so the
rule set is repeated on both sides.

$uri is the normalised, percent-decoded path, so /portal%5Fmodifier and
/a/b/portal_modifier are matched too. Nothing in Climate-ADAPT has a content
id or view named any of the tokens below, so this cannot produce false 403s.
Checked against the live catalog on 2026-12-18: no content in Climate-ADAPT has
an id of maintenance, sentry, manage, manage_content, controlpanel,
control-panel, control_panel or admin, and no path exists under /admin or
/maintenance.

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

Status codes are deliberately split, the same way the frontend nginx splits
them: portal tools are 403 (they exist, they are simply not for the web), while
/_admin and /admin are 404 (a path that is not served should look missing).
*/}}
{{- define "cca-backend.ingressClassicToolGuard" -}}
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

{{/*
Security headers previously set by Apache.
X-Frame-Options remains disabled for embed-chart paths, matching the old behavior.
*/}}
{{- define "cca-backend.ingressSecurityHeaders" -}}
if ($request_uri !~ "^/.*embed-chart") {
  more_set_headers "X-Frame-Options: SAMEORIGIN";
}
more_set_headers "Strict-Transport-Security: max-age=15768000;";
more_set_headers "X-Content-Type-Options: nosniff";
more_set_headers "Referrer-Policy: strict-origin-when-cross-origin";
# Expect-CT removed 2026-12-11: Chrome dropped the header in 94 (October 2021)
# and CT enforcement moved into the network layer; Firefox and Safari never
# implemented it. Nothing can report to it any more, so all it did was publish
# an internal Sentry endpoint and key on every response.
more_set_headers "Server: HTTPS";
# 0, not 1 - the XSS auditor is gone from modern browsers and was an attack
# surface in the legacy ones. Omitting it leaves the auditor enabled there, so
# disable it explicitly. The CSP is the real control.
more_set_headers "X-XSS-Protection: 0";
{{- end }}

{{/*
Render .Values.ingress.annotations except the keys this chart's own ingress
templates already set.

Two keys are owned by the templates and must not be appended a second time:

  configuration-snippet  - the tool guards live here (see ingressValuesSnippet,
                           which merges whatever values carries into the same
                           block rather than dropping it)
  proxy-body-size        - hardcoded to 100m in api-, images-, vibriomap- and
                           decode-folder-filter-ingress.yaml, and also present
                           in this chart's default values.yaml

An ingress annotation block is a YAML map, so appending the values verbatim
under a key the template already wrote produces a duplicate key. Helm renders it
and Kubernetes rejects it - kubeconform catches it as `key
"nginx.ingress.kubernetes.io/proxy-body-size" already set in map`. That has been
latent on main for a while: it only shows when the chart is rendered with the
default values, which is what the CI lint job does, and the job only validates
charts a PR touched. Production never hit it because the deployed cca-backend
values carry only cert-manager.io/cluster-issuer under ingress.annotations.

The fix is to skip the owned keys, not to delete the hardcoded 100m: the
deployed values do not set proxy-body-size, so removing the template line would
have dropped the 100 MiB upload limit in production.
*/}}
{{- define "cca-backend.ingressAnnotationsWithoutOwned" -}}
{{- $omitted := omit (default dict .Values.ingress.annotations) "nginx.ingress.kubernetes.io/configuration-snippet" "nginx.ingress.kubernetes.io/proxy-body-size" -}}
{{- with $omitted }}
{{- toYaml . }}
{{- end }}
{{- end -}}

{{/*
The configuration-snippet carried by .Values.ingress.annotations, if any.

Appended to the ingress's own snippet so that a values-level snippet and the
tool guards coexist in the single configuration-snippet key an ingress allows.
Guards come first: a 403 must win over a values-level 301.
*/}}
{{- define "cca-backend.ingressValuesSnippet" -}}
{{- $ann := default dict .Values.ingress.annotations -}}
{{- index $ann "nginx.ingress.kubernetes.io/configuration-snippet" | default "" -}}
{{- end -}}
