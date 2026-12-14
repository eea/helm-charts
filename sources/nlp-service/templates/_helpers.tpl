{{/*
Expand the name of the chart.
*/}}
{{- define "nlp-service.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "nlp-service.fullname" -}}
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
{{- define "nlp-service.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "nlp-service.labels" -}}
helm.sh/chart: {{ include "nlp-service.chart" . }}
{{ include "nlp-service.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "nlp-service.selectorLabels" -}}
app.kubernetes.io/name: {{ include "nlp-service.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Pod-level seccomp profile (emitted only when the securityContext layer is
enabled for this component).
Pass: (dict "root" . "component" "<name>")
*/}}
{{- define "nlp-service.podSecurityContext" -}}
{{- $sc := .root.Values.securityContext -}}
{{- $on := $sc.enabled }}
{{- if hasKey $sc.components .component }}
{{- $on = and $sc.enabled (index $sc.components .component) }}
{{- end }}
{{- $fsGroup := false }}
{{- if and $sc.fsGroup $sc.fsGroupFor }}
{{- if has .component $sc.fsGroupFor }}
{{- $fsGroup = true }}
{{- end }}
{{- end }}
{{- $uid := "" }}
{{- $hasUid := false }}
{{- if $sc.runAsUser }}
{{- if hasKey $sc.runAsUser .component }}
{{- $uid = index $sc.runAsUser .component }}
{{- $hasUid = true }}
{{- end }}
{{- end }}
{{- if or $on $fsGroup }}
securityContext:
  {{- if and $on $hasUid }}
  runAsNonRoot: true
  runAsUser: {{ $uid }}
  runAsGroup: {{ $uid }}
  {{- end }}
  {{- if $on }}
  seccompProfile:
    type: {{ $sc.seccompProfile }}
  {{- end }}
  {{- if $fsGroup }}
  fsGroup: {{ $sc.fsGroup }}
  {{- else if and $on $hasUid }}
  fsGroup: {{ $uid }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Container-level security context, shared by every container in the chart
(nlp-searchlib incl. its init container, tika, rsync, scrubber).

Baseline (always rendered, for every component): runAsNonRoot=false, no
privilege escalation, writable root filesystem. runAsNonRoot/runAsUser are
per-component (securityContext.runAsNonRoot/.runAsUser maps) and require the
non-root image builds (the *-nonroot overlays); components not listed in the
maps keep the root baseline (e.g. the deferred rsync utility).

When the layer is enabled for the component, additionally: drop ALL
capabilities, and a read-only root filesystem when
securityContext.readOnlyRootFilesystem.

Per-component opt-out (securityContext.components.<name>: false) keeps a
workload on the baseline only — for components that cannot roll in the
target environment (a spec change rolls the pod; e.g. the scrubber while
the cluster has no pod-to-internet egress — see the 01prod drift doc §8).
Pass: (dict "root" . "component" "<name>")
*/}}
{{- define "nlp-service.secctxEnabledFor" -}}
{{- $sc := .root.Values.securityContext -}}
{{- $on := $sc.enabled }}
{{- if hasKey $sc.components .component }}
{{- $on = and $sc.enabled (index $sc.components .component) }}
{{- end }}
{{- if $on }}true{{ end }}
{{- end }}

{{- define "nlp-service.containerSecurityContext" -}}
{{- $sc := .root.Values.securityContext -}}
{{- $on := $sc.enabled }}
{{- if hasKey $sc.components .component }}
{{- $on = and $sc.enabled (index $sc.components .component) }}
{{- end }}
{{- $runAsNonRoot := false }}
{{- $runAsUser := "" }}
{{- $hasRunAsUser := false }}
{{- if $sc.runAsNonRoot }}
{{- if hasKey $sc.runAsNonRoot .component }}
{{- $runAsNonRoot = index $sc.runAsNonRoot .component }}
{{- end }}
{{- end }}
{{- if $sc.runAsUser }}
{{- if hasKey $sc.runAsUser .component }}
{{- $runAsUser = index $sc.runAsUser .component }}
{{- $hasRunAsUser = true }}
{{- end }}
{{- end }}
runAsNonRoot: {{ $runAsNonRoot }}
{{- if $hasRunAsUser }}
runAsUser: {{ $runAsUser }}
{{- end }}
allowPrivilegeEscalation: false
{{- $readOnlyRoot := $sc.readOnlyRootFilesystem | default false }}
{{- if $sc.readOnlyRootFilesystemByComponent }}
{{- if hasKey $sc.readOnlyRootFilesystemByComponent .component }}
{{- $readOnlyRoot = index $sc.readOnlyRootFilesystemByComponent .component }}
{{- end }}
{{- end }}
readOnlyRootFilesystem: {{ and $on $readOnlyRoot }}
{{- if and $on ($sc.dropAllCapabilities | default true) }}
capabilities:
  drop:
  - ALL
{{- end }}
{{- end }}