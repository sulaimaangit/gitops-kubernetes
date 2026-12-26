{{- define "demo-api.selector" -}}
app.kubernetes.io/name: demo-api
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "demo-api.labels" -}}
{{ include "demo-api.selector" . }}
app.kubernetes.io/version: {{ .Values.image.tag | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}
