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
Block traversal to the CMFEditions portal_modifier tool.

Zope acquisition makes portal_modifier reachable at any depth in a path, so
match the whole normalised, percent-decoded $uri before requests are rewritten
to VirtualHostBase and forwarded to Plone.
*/}}
{{- define "appl.blockPortalModifier" -}}
if ($uri ~* "portal_modifier") {
  return 403;
}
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

{{- define "clms-backend.varnishVcl" -}}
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

{{- define "clms-backend.ploneJobNeedsWritableConfig" -}}
{{- $needsConfig := false -}}
{{- range $key, $value := .Values.plone.environment -}}
{{- if and $value (hasPrefix "CORS_" $key) -}}
{{- $needsConfig = true -}}
{{- end -}}
{{- end -}}
{{- $needsConfig -}}
{{- end }}

{{- define "clms-backend.ploneJobPodSettings" -}}
{{- $baseline := dict "runAsNonRoot" true "runAsUser" 500 "runAsGroup" 500 "fsGroup" 500 "seccompProfile" (dict "type" "RuntimeDefault") -}}
securityContext:
  {{- toYaml (mergeOverwrite (omit (.job.podSecurityContext | default dict) "seccompProfile") $baseline) | nindent 2 }}
{{- if .writableConfig }}
initContainers:
- name: prepare-plone-config
  image: "{{ .root.Values.image.repository }}:{{ .root.Values.image.tag | default .root.Chart.AppVersion }}"
  command: ["/bin/sh", "-ec", "cp -R /app/etc/. /config/"]
  {{- include "clms-backend.ploneJobSecurityContext" dict | nindent 2 }}
  volumeMounts:
  - name: config
    mountPath: /config
{{- end }}
{{- end }}

{{- define "clms-backend.ploneJobSecurityContext" -}}
{{- $baseline := dict "runAsNonRoot" true "runAsUser" 500 "runAsGroup" 500 "privileged" false "allowPrivilegeEscalation" false "readOnlyRootFilesystem" true "capabilities" (dict "drop" (list "ALL")) "seccompProfile" (dict "type" "RuntimeDefault") "procMount" "Default" -}}
securityContext:
  {{- toYaml (mergeOverwrite (omit . "capabilities" "seccompProfile") $baseline) | nindent 2 }}
{{- end }}

{{- define "clms-backend.ploneJobContainerSettings" -}}
{{ include "clms-backend.ploneJobSecurityContext" (.job.securityContext | default dict) }}
volumeMounts:
- name: data
  mountPath: /data
- name: tmp
  mountPath: /tmp
{{- if .writableConfig }}
- name: config
  mountPath: /app/etc
{{- end }}
{{- end }}

{{- define "clms-backend.ploneJobVolumes" -}}
volumes:
- name: data
  emptyDir: {}
- name: tmp
  emptyDir: {}
{{- if .writableConfig }}
- name: config
  emptyDir: {}
{{- end }}
{{- end }}
