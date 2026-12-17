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
Name of the Secret holding the Redis password (existingSecret wins).
*/}}
{{- define "cca-backend.redisAuthSecretName" -}}
{{- if .Values.redis.auth.existingSecret -}}
{{- .Values.redis.auth.existingSecret -}}
{{- else -}}
{{- printf "%s-redis-auth" .Release.Name -}}
{{- end -}}
{{- end }}

{{/*
Resolve the release version used in BACKEND_VERSION and SENTRY_RELEASE.
*/}}
{{- define "cca-backend.releaseVersion" -}}
{{- if .component.releaseVersion -}}
{{- .component.releaseVersion -}}
{{- else if .root.Values.releaseVersion -}}
{{- .root.Values.releaseVersion -}}
{{- else -}}
{{- .root.Chart.AppVersion -}}
{{- end -}}
{{- end }}

{{/*
Render the shared Plone-related environment variables.
*/}}
{{- define "cca-backend.backendEnv" -}}
{{- $root := .root -}}
{{- $component := .component | default dict -}}
{{- $env := merge (deepCopy (default dict $root.Values.commonEnv)) (deepCopy (default dict $component.environment)) -}}
{{- $reserved := list "SERVER_NAME" "SENTRY_SITE" "GRAYLOG_FACILITY" "BACKEND_VERSION" "SENTRY_RELEASE" "TZ" "RELSTORAGE_DSN" "REDIS_HOST" "REDIS_PORT" "REDIS_PASSWORD" -}}
- name: SERVER_NAME
  value: "{{ $root.Values.plone.hostname }}"
- name: SENTRY_SITE
  value: "{{ default $root.Values.plone.hostname (get $env "SENTRY_SITE") }}"
- name: GRAYLOG_FACILITY
  value: "{{ default $root.Values.plone.hostname (get $env "GRAYLOG_FACILITY") }}"
- name: BACKEND_VERSION
  value: "{{ include "cca-backend.releaseVersion" (dict "root" $root "component" $component) }}"
- name: SENTRY_RELEASE
  value: "{{ default (include "cca-backend.releaseVersion" (dict "root" $root "component" $component)) (get $env "SENTRY_RELEASE") }}"
- name: TZ
  value: "{{ default $root.Values.timezone (get $env "TZ") }}"
{{- if $root.Values.plone.database.existingSecret }}
{{- /*
The DSN carries the password, so it lives in a Secret whole - a single env var
cannot be assembled from a secretKeyRef plus literal text. The Secret value is
the complete RelStorage DSN string.
*/}}
- name: RELSTORAGE_DSN
  valueFrom:
    secretKeyRef:
      name: {{ $root.Values.plone.database.existingSecret }}
      key: {{ default "RELSTORAGE_DSN" $root.Values.plone.database.secretKey }}
{{- else }}
- name: RELSTORAGE_DSN
  value: "host='postgres' dbname='{{ $root.Values.plone.database.POSTGRES_DB }}' user='{{ $root.Values.plone.database.POSTGRES_USER }}' password='{{ $root.Values.plone.database.POSTGRES_PASSWORD }}'"
{{- end }}
{{- if $root.Values.redis.enabled }}
- name: REDIS_HOST
  value: "redis"
- name: REDIS_PORT
  value: "{{ default "6379" (get $env "REDIS_PORT") }}"
{{- /*
Supplied to every Redis client in the release so that flipping redis.auth.enabled
only requires the one-line client change, not a chart change. Harmless while
auth is off: the clients ignore a variable they never read. See the note in
values.yaml for which clients still need patching.
*/}}
{{- if $root.Values.redis.auth.enabled }}
- name: REDIS_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "cca-backend.redisAuthSecretName" $root }}
      key: {{ $root.Values.redis.auth.secretKey }}
{{- end }}
{{- end }}
{{- range $key, $value := $env }}
{{- if and $value (not (has $key $reserved)) }}
- name: {{ $key }}
  value: {{ $value | quote }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Render an image reference from an image values block, honouring an optional
`digest`. A digest is what makes a tag mean anything: `redis:7-alpine` is a
moving target, `redis:7-alpine@sha256:7b17...` is a frozen one.
*/}}
{{- define "appl.imageRef" -}}
{{- $i := . -}}
{{ printf "%s:%s" $i.repository $i.tag }}{{- with $i.digest }}@{{ . }}{{- end -}}
{{- end -}}

{{/*
Shared mounts used by the Plone family of workloads (plone, plone-translate,
entrasync, zodbpack - all the same image).

The two emptyDirs are not optional extras: they are what makes
readOnlyRootFilesystem possible. In the image, /data holds only four empty
directories (blobstorage, cache, filestorage, logs) which the entrypoint
recreates anyway, and today they are written into the container's writable
layer, i.e. they are already thrown away on every pod restart. An emptyDir has
exactly the same lifetime, is disk-backed (not tmpfs, so it costs no node RAM),
and it is the only thing left writable once the root filesystem is read-only.
*/}}
{{- define "cca-backend.sharedVolumeMounts" -}}
- name: plone-data
  mountPath: /data
- name: plone-tmp
  mountPath: /tmp
{{- if .Values.persistence.data.enabled }}
- name: shared-data
  mountPath: {{ .Values.persistence.data.mountPath }}
{{- end }}
{{- if .Values.persistence.legacyImport.enabled }}
- name: legacy-import-data
  mountPath: {{ .Values.persistence.legacyImport.mountPath }}
{{- end }}
{{- end }}

{{/*
Shared volumes used by the Plone family of workloads.
*/}}
{{- define "cca-backend.sharedVolumes" -}}
- name: plone-data
  emptyDir: {}
- name: plone-tmp
  emptyDir: {}
{{- if .Values.persistence.data.enabled }}
- name: shared-data
  persistentVolumeClaim:
    claimName: {{ .Values.persistence.data.existingClaim | default (printf "%s-shared-data" .Release.Name) }}
{{- end }}
{{- if .Values.persistence.legacyImport.enabled }}
- name: legacy-import-data
  persistentVolumeClaim:
    claimName: {{ .Values.persistence.legacyImport.existingClaim | default (printf "%s-legacy-import" .Release.Name) }}
{{- end }}
{{- end }}

{{/*
Render the Varnish VCL.

The image ships a default.vcl full of <VARNISH_*> placeholders and fills them in
at start-up with /update_vcl_from_env.sh, which does `sed -i` over the files in
/etc/varnish. That start-up rewrite is the whole reason the container needs
root, and it also means the VCL that actually runs depends on ENV defaults baked
into the image - production never sets VARNISH_STATIC_TTL, yet the VCL it runs
says `1d` because the image says so.

Substituting at render time fixes both: the VCL becomes a reviewable artifact in
git, and varnishd can be started directly with a read-only /etc. The defaults
below are copied from the image's own ENV so the rendered VCL matches what
production runs today.
*/}}
{{- define "cca-backend.varnishVcl" -}}
{{- $vcl := .Files.Get "files/varnish/default.vcl" -}}
{{- if not $vcl }}
{{- fail "files/varnish/default.vcl is missing - the chart must ship the VCL it renders" }}
{{- end }}
{{- $env := (or .Values.varnish.environment (dict)) -}}
{{- $subs := dict
      "VARNISH_BACKEND" (default "backend-plone" .Values.varnish.backend)
      "VARNISH_BACKEND_PORT" (printf "%v" (default 8080 .Values.varnish.port))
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