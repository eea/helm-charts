{{- define "airflow.secrets.name" -}}
{{- if .Values.airflowSecrets.existingSecretName -}}
{{ .Values.airflowSecrets.existingSecretName | quote }}
{{- else -}}
{{ printf "%s-airflow-secrets" .Release.Name | quote }}
{{- end }}
{{- end }}
