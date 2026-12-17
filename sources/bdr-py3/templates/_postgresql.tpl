{{/*
PostgreSQL for the registries (bdr-registry, notifications, european cache
registry), with the official postgres image.
*/}}
{{- define "appl.postgresql.fullname" -}}
{{- if .Values.postgresql.fullnameOverride }}
{{- .Values.postgresql.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-postgresql" .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
app.kubernetes.io/name: postgresql is what the registry sub-charts' egress
NetworkPolicies select
*/}}
{{- define "appl.postgresql.selectorLabels" -}}
app.kubernetes.io/name: postgresql
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: database
{{- end }}

{{/*
All labels but app.kubernetes.io/component: the database's objects add
"database" (appl.postgresql.labels), the backup's "database-backup"
*/}}
{{- define "appl.postgresql.commonLabels" -}}
helm.sh/chart: {{ include "appl.chart" . }}
app.kubernetes.io/name: postgresql
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Values.postgresql.image.tag | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "appl.postgresql.labels" -}}
{{ include "appl.postgresql.commonLabels" . }}
app.kubernetes.io/component: database
{{- end }}

{{- define "appl.postgresql.secretName" -}}
{{- .Values.postgresql.auth.existingSecret | default (include "appl.postgresql.fullname" .) }}
{{- end }}


{{/*
PGOPTIONS for the superuser's own sessions (prepare, backup, restore). A
database's owner may set options on it (ALTER DATABASE ... SET) that apply to
every session in that database, these too: run it as another role,
read-only, with a timeout, or with a search_path that finds the owner's
functions before the system's. Options given when connecting take precedence
over those.
*/}}
{{- define "appl.postgresql.sessionOptions" -}}
-c role=none -c default_transaction_read_only=off -c search_path=pg_catalog,pg_temp -c statement_timeout=0 -c lock_timeout=0 -c idle_in_transaction_session_timeout=0 -c idle_session_timeout=0 -c exit_on_error=off
{{- end }}

{{/*
A shell function for the scripts: a database name as the dbname of a
connection string. psql -d, pg_dump -d and pg_restore -d read a name with
"=" in it as a connection string of its own.
*/}}
{{- define "appl.postgresql.conninfoFunction" -}}
conninfo() {
  local v=${1//\\/\\\\}
  printf "dbname='%s'" "${v//\'/\\\'}"
}
{{- end }}
