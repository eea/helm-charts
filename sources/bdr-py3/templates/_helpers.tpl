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
Use a caller-managed Secret when configured, otherwise use the Secret rendered
by this chart.
*/}}
{{- define "appl.instanceSecretName" -}}
{{- default (printf "%s-instance-env" (include "appl.fullname" .)) .Values.instance.existingSecret }}
{{- end }}

{{/*
The admin auth Secret can likewise be supplied externally. Both nginx and
Traefik references must use this helper so switching ingress implementations
keeps the selected Secret name.
*/}}
{{- define "appl.adminAuthSecretName" -}}
{{- default (printf "%s-admin-basic-auth" (include "appl.fullname" .)) .Values.apache.adminAuth.existingSecret }}
{{- end }}

{{/*
Use a caller-managed sync token Secret when configured, otherwise use the
Secret rendered by this chart.
*/}}
{{- define "appl.syncTokenSecretName" -}}
{{- default (printf "%s-sync-tokens" (include "appl.fullname" .)) .Values.cron.tokenSecretName }}
{{- end }}

{{/*
Egress to the cluster DNS: the pods of kube-system, all of them unless
global.clusterDnsPodSelector narrows them (the labels of the DNS pods differ
between distributions, and a selector that matches nothing breaks name
resolution: set it only where it was checked on the cluster).
*/}}
{{- define "appl.dnsEgressRule" -}}
- to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
      {{- with (.Values.global).clusterDnsPodSelector }}
      podSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
  ports:
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
{{- end }}

{{/*
An IPv4 address as an integer.
*/}}
{{- define "appl.ipv4ToInt" -}}
{{- $o := splitList "." (toString .) -}}
{{- add (mul (index $o 0 | int64) 16777216) (mul (index $o 1 | int64) 65536) (mul (index $o 2 | int64) 256) (index $o 3 | int64) -}}
{{- end }}

{{/*
The body of a NetworkPolicy ipBlock peer: cidr, and as except the entries of
"except" plus those of "clusterCidrs" (global.clusterCidrs: the
cluster's pod and service networks and link-local addresses) that lie inside
cidr. Kubernetes rejects an except entry outside the cidr, so a narrow range
(192.0.2.0/24) gets no except. IPv6 ranges get the explicit except only.
Usage: include "appl.ipBlock" (dict "cidr" "0.0.0.0/0" "except" list "clusterCidrs" list)
*/}}
{{- define "appl.ipBlock" -}}
{{- $cidr := toString .cidr -}}
{{- $except := list -}}
{{- range (.except | default list) }}{{ $except = append $except (toString .) }}{{ end -}}
{{- if and (contains "/" $cidr) (not (contains ":" $cidr)) -}}
{{- $c := splitList "/" $cidr -}}
{{- $cIp := include "appl.ipv4ToInt" (index $c 0) | int64 -}}
{{- $cLen := index $c 1 | int -}}
{{- $size := 1 | int64 -}}
{{- range until (sub 32 $cLen | int) }}{{ $size = mul $size 2 }}{{ end -}}
{{- range (.clusterCidrs | default list) -}}
{{- $e := splitList "/" (toString .) -}}
{{- if and (eq (len $e) 2) (not (contains ":" (toString .))) -}}
{{- $eIp := include "appl.ipv4ToInt" (index $e 0) | int64 -}}
{{- $eLen := index $e 1 | int -}}
{{- if and (gt $eLen $cLen) (eq (div $eIp $size) (div $cIp $size)) -}}
{{- $except = append $except (toString .) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $block := dict "cidr" $cidr -}}
{{- with ($except | uniq) }}{{ $_ := set $block "except" . }}{{ end -}}
{{- toYaml $block -}}
{{- end }}

{{/*
Egress rules given as raw NetworkPolicy rules (to / ports), with the cluster
ranges added to the except list of their ipBlock peers (see appl.ipBlock).
Usage: include "appl.rawEgressRules" (dict "rules" list "clusterCidrs" list)
*/}}
{{- define "appl.rawEgressRules" -}}
{{- $clusterCidrs := .clusterCidrs -}}
{{- $rules := list -}}
{{- range .rules -}}
{{- $rule := deepCopy . -}}
{{- with .to -}}
{{- $to := list -}}
{{- range . -}}
{{- if hasKey . "ipBlock" -}}
{{- $to = append $to (dict "ipBlock" (include "appl.ipBlock" (dict "cidr" .ipBlock.cidr "except" .ipBlock.except "clusterCidrs" $clusterCidrs) | fromYaml)) -}}
{{- else -}}
{{- $to = append $to . -}}
{{- end -}}
{{- end -}}
{{- $_ := set $rule "to" $to -}}
{{- end -}}
{{- $rules = append $rules $rule -}}
{{- end -}}
{{- toYaml $rules -}}
{{- end }}

{{/*
The cron jobs' container securityContext: securityContext, with a read-only
root filesystem (the jobs write nothing but /tmp, an emptyDir, and their
volumes).
*/}}
{{- define "appl.cronSecurityContext" -}}
{{- toYaml (mustMergeOverwrite (deepCopy (.Values.securityContext | default dict)) (dict "readOnlyRootFilesystem" true)) }}
{{- end }}

{{/*
Valkey's password Secret: valkey.auth.existingSecret, else the one this chart
renders from valkey.auth.password. Key: valkey.auth.existingSecretKey (password).
*/}}
{{- define "appl.valkeyAuthSecretName" -}}
{{- default (printf "%s-valkey-auth" (include "appl.fullname" .)) .Values.valkey.auth.existingSecret }}
{{- end }}
{{- define "appl.valkeyAuthEnabled" -}}
{{- if and .Values.valkey.enabled (.Values.valkey.auth | default dict).enabled }}true{{ end }}
{{- end }}

{{/*
checksum/valkey-auth for the pod templates that read valkey.auth (Valkey and
the Zope instances): a new password, or another existingSecret or key, then
rolls both in the same upgrade, instead of Zope getting the new password while
Valkey still runs with the old one. A change inside an existingSecret is not
seen (as for instance.existingSecret): restart both by hand. Empty without
valkey.auth.
*/}}
{{- define "appl.valkeyAuthChecksum" -}}
{{- if include "appl.valkeyAuthEnabled" . }}
{{- $a := .Values.valkey.auth }}
{{- printf "%s/%s/%s" ($a.existingSecret | default "") ($a.existingSecretKey | default "password") (ternary "" ($a.password | default "" | toString) (not (empty $a.existingSecret))) | sha256sum }}
{{- end }}
{{- end }}

{{- /*
Egress to the ingress controllers, for pods that call a site served by this
cluster (instance.networkPolicy.egress.ingressControllers): one rule per entry,
the entry's NetworkPolicy peer (without "ports") on its ports (default 80, 443).
The ports are the controller pods' container ports: the policy is checked after
the load balancer's DNAT, so Traefik's 8000/8443 (web, websecure), not 80/443.
*/}}
{{- define "appl.ingressControllerEgress" -}}
{{- range . }}
{{- $ports := .ports | default (list 80 443) }}
- to:
    - {{ toYaml (omit . "ports") | nindent 6 | trim }}
  ports:
  {{- range $ports }}
  {{- if not (regexMatch "^[0-9]+$" (toString .)) }}
  {{- fail (printf "instance.networkPolicy.egress.ingressControllers: port %v is not a port number" .) }}
  {{- end }}
    - protocol: TCP
      port: {{ . }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
The containers that start Zope (the image's entrypoint) with a read-only root
filesystem: what Zope writes goes to emptyDirs.
- /opt/zope/etc: the entrypoint generates zodb.conf and fills zope.conf and
  zope.ini from the environment, so the zope-etc init container first copies
  the image's etc into it.
- /opt/zope/var: Zope's clienthome (its pid file, and the blob and zip caches
  when they have no volume of their own, mounted inside it).
Measured with the 6.3-16 images (2026-12-14), in the paths tested (startup,
ZEO with shared and cached blobs, the zip cache, Beaker sessions in Valkey, ZMI
uploads, zconsole run): nothing else is written outside these, /tmp and the
data volumes. zope.i18n compiles the .mo files missing in
site-packages at startup: an image without them only logs a warning per file
(the base image compiles them at build).
*/}}
{{- define "appl.zopeEtcInitContainer" -}}
- name: zope-etc
  image: "{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}"
  imagePullPolicy: {{ .Values.image.pullPolicy }}
  {{- with .Values.securityContext }}
  securityContext:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  command: ["cp", "-R", "/opt/zope/etc/.", "/zope-etc/"]
  resources:
    requests:
      cpu: 10m
      memory: 16Mi
    limits:
      memory: 64Mi
  volumeMounts:
    - name: zope-etc
      mountPath: /zope-etc
{{- end }}

{{- define "appl.zopeWritableMounts" -}}
- name: zope-etc
  mountPath: /opt/zope/etc
- name: zope-var
  mountPath: /opt/zope/var
{{- end }}

{{- define "appl.zopeWritableVolumes" -}}
- name: zope-etc
  emptyDir: {}
- name: zope-var
  emptyDir: {}
{{- end }}

{{/*
ingress.adminSourceRanges as a list (it may be a list, or a comma-separated
string from a form field), each entry checked to be an IPv4 or IPv6 CIDR.
Prints JSON: fromJsonArray (include "appl.adminSourceRanges" .)
*/}}
{{- define "appl.adminSourceRanges" -}}
{{- $ranges := .Values.ingress.adminSourceRanges | default list }}
{{- if kindIs "string" $ranges }}
{{- $ranges = regexSplit "\\s*,\\s*" (trim $ranges) -1 | compact }}
{{- end }}
{{- range $ranges }}
{{- $r := toString . }}
{{- $v4 := regexMatch "^[0-9]{1,3}(\\.[0-9]{1,3}){3}/[0-9]{1,3}$" $r }}
{{- if not (or $v4 (regexMatch "^[0-9A-Fa-f:]*:[0-9A-Fa-f:]*/[0-9]{1,3}$" $r)) }}
{{- fail (printf "ingress.adminSourceRanges: %q is not a CIDR (e.g. 192.0.2.0/24)" $r) }}
{{- end }}
{{- /* ::ffff:0:0/96 (IPv4-mapped) is 0.0.0.0/0 to the controller's parser */}}
{{- if and (not $v4) (regexMatch "^0{0,4}:" $r) }}
{{- fail (printf "ingress.adminSourceRanges: %q is in ::/16 (IPv4-mapped and special addresses); give IPv4 ranges as IPv4" $r) }}
{{- end }}
{{- $bits := atoi (regexReplaceAll "^.*/0*([0-9])" $r "$1") }}
{{- if $v4 }}
{{- range splitList "." (regexReplaceAll "/.*$" $r "") }}
{{- if gt (atoi .) 255 }}
{{- fail (printf "ingress.adminSourceRanges: %q is not an IPv4 address" $r) }}
{{- end }}
{{- end }}
{{- end }}
{{- /* the prefix as a number: "/00" is /0 to the controller */}}
{{- if or (and $v4 (or (lt $bits 8) (gt $bits 32))) (and (not $v4) (or (lt $bits 32) (gt $bits 128))) }}
{{- fail (printf "ingress.adminSourceRanges: %q: the prefix must be /8 to /32 (IPv4) or /32 to /128 (IPv6)" $r) }}
{{- end }}
{{- end }}
{{- toJson $ranges }}
{{- end }}

{{/*
appl.adminPathParents: the admin paths' parents (registry, notifications),
regex-quoted, as JSON. appl.adminDecodeGuard: guard for the main Ingress
(nginx), a path under one of those parents (/registry, /notifications) that still holds a "%" after nginx's
decoding. Apache proxies those paths with [NE], so the backend decodes them
once more: /registry/%2561dmin/ is /registry/%61dmin/ to nginx (no admin
Ingress match) and /registry/admin/ to the registry. Refused here, such a
path cannot reach an admin page without the admin Ingress's checks. In
gatewayAPI mode the Traefik Middleware <fullname>-admin-decode-guard does the
same (traefik-middleware.yaml).
*/}}
{{- define "appl.adminPathParents" -}}
{{- $parents := list }}
{{- range .Values.ingress.adminPaths }}
{{- $p := trimSuffix "/" .path }}
{{- $parent := regexReplaceAll "/[^/]*$" $p "" }}
{{- if $parent }}{{- $parents = append $parents (regexQuoteMeta (trimPrefix "/" $parent)) }}{{- end }}
{{- end }}
{{- toJson ($parents | uniq) }}
{{- end }}

{{- define "appl.adminDecodeGuard" -}}
{{- with fromJsonArray (include "appl.adminPathParents" .) }}
# a second decoding (Apache [NE]) must not turn a path into an admin one
if ($uri ~ "^/+({{ join "|" . }})/.*%") {
  return 404;
}
{{- end }}
{{- end }}

{{/*
ingress.responseHeaders, as a JSON list: with ingress.cspReportUri set, the
Content-Security-Policy also sends its violation reports there (report-uri,
and report-to with a Reporting-Endpoints header).
*/}}
{{- define "appl.responseHeaders" -}}
{{- $uri := .Values.ingress.cspReportUri | default "" -}}
{{- if and (not $uri) .Values.ingress.cspReportSentryDSN -}}
{{- /* Zope's Sentry DSN, https://<key>@<host>[/<path>]/<project>, gives the
security endpoint https://<host>[/<path>]/api/<project>/security/?sentry_key=<key> */ -}}
{{- $dsn := ((.Values.instance).env).sentryDSN | default "" -}}
{{- $re := "^https://([0-9a-f]+)(:[^@]*)?@([^/@\\s]+)(/.*)?/([0-9]+)/?$" -}}
{{- if not (regexMatch $re $dsn) -}}
{{- fail "ingress.cspReportSentryDSN: instance.env.sentryDSN is not set (instance.existingSecret?) or not a Sentry DSN (https://<key>@<host>/<project>): set ingress.cspReportUri instead" -}}
{{- end -}}
{{- $uri = regexReplaceAll $re $dsn "https://${3}${4}/api/${5}/security/?sentry_key=${1}" -}}
{{- end -}}
{{- if and $uri (not (regexMatch "^https://[^\\s\"';,]+$" $uri)) -}}
{{- fail (printf "ingress.cspReportUri: %q is not an https URL (no spaces, quotes, ; or ,)" $uri) -}}
{{- end -}}
{{- $out := list -}}
{{- range (.Values.ingress.responseHeaders | default list) -}}
{{- if and $uri (eq (lower .name) "content-security-policy") -}}
{{- $out = append $out (dict "name" .name "value" (printf "%s; report-uri %s; report-to csp-endpoint" (trimSuffix ";" (trim .value)) $uri)) -}}
{{- else -}}
{{- $out = append $out . -}}
{{- end -}}
{{- end -}}
{{- if and $uri .Values.ingress.responseHeaders -}}
{{- $out = append $out (dict "name" "Reporting-Endpoints" "value" (printf "csp-endpoint=\"%s\"" $uri)) -}}
{{- end -}}
{{- toJson $out -}}
{{- end -}}
