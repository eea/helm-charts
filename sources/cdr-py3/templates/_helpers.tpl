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
An IPv4 address as an integer.
*/}}
{{- define "appl.ipv4ToInt" -}}
{{- $o := splitList "." . -}}
{{- add (mul (atoi (index $o 0)) 16777216) (mul (atoi (index $o 1)) 65536) (mul (atoi (index $o 2)) 256) (atoi (index $o 3)) -}}
{{- end }}

{{/*
The "except" list of an egress ipBlock, as JSON: the rule's own "except" plus
every range of "clusterCidrs" (the pod, service and link-local ranges) that
lies strictly inside "cidr" (Kubernetes rejects an except outside it). This
keeps the broad egress rules (e.g. 0.0.0.0/0) from reaching in-cluster pods,
services or the metadata endpoint. IPv6 blocks get only their own "except".
Usage: include "appl.ipBlockExcept" (dict "cidr" "0.0.0.0/0" "except" list "clusterCidrs" list) | fromJsonArray
*/}}
{{- define "appl.ipBlockExcept" -}}
{{- $result := list -}}
{{- range (.except | default list) -}}
{{- $result = append $result . -}}
{{- end -}}
{{- if not (contains ":" .cidr) -}}
{{- $outer := splitList "/" .cidr -}}
{{- $outerPrefix := 32 -}}
{{- if gt (len $outer) 1 -}}{{- $outerPrefix = atoi (index $outer 1) -}}{{- end -}}
{{- $pow := 1 -}}
{{- range until (sub 32 $outerPrefix | int) -}}
{{- $pow = mul $pow 2 -}}
{{- end -}}
{{- $outerNet := div (include "appl.ipv4ToInt" (index $outer 0) | atoi) $pow -}}
{{- range (.clusterCidrs | default list) -}}
{{- if not (contains ":" .) -}}
{{- $inner := splitList "/" . -}}
{{- $innerPrefix := 32 -}}
{{- if gt (len $inner) 1 -}}{{- $innerPrefix = atoi (index $inner 1) -}}{{- end -}}
{{- if and (gt $innerPrefix $outerPrefix) (eq (div (include "appl.ipv4ToInt" (index $inner 0) | atoi) $pow) $outerNet) -}}
{{- $result = append $result . -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $result | uniq | toJson -}}
{{- end }}

{{/*
The instance Secret: instance.existingSecret (created out-of-band, with the keys
SESSION_SECRET, RABBITMQ_PASS and SENTRY_DSN), else the one this chart renders
from instance.env.
*/}}
{{- define "appl.instanceSecretName" -}}
{{- default (printf "%s-instance-env" (include "appl.fullname" .)) .Values.instance.existingSecret }}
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
REDIS_PASSWORD for the pods that run Zope code (the instances and the cron
jobs), while Valkey requires a password: one env entry, else nothing.
Products.Reportek adds it to REDIS_URL.
*/}}
{{- define "appl.valkeyPasswordEnv" -}}
{{- if include "appl.valkeyAuthEnabled" . }}
- name: REDIS_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "appl.valkeyAuthSecretName" . }}
      key: {{ .Values.valkey.auth.existingSecretKey | default "password" }}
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
