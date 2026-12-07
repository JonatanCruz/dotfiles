# Lo que escribió el dueño en un prompt (UserPromptSubmit). Los mensajes de otros
# agentes, las notificaciones de tareas, los avisos del sistema y los resúmenes de
# una conversación anterior llegan por el mismo evento y se quitan.
#
# Un bloque cuenta sólo si su etiqueta abre una línea. El de agente cierra con
# </agent-message> en su propia línea; sin cerrar, se quita hasta el final.
# [SYSTEM NOTIFICATION se quita hasta la primera línea vacía o la primera que abre
# una etiqueta.
#
# Uso: jq -r -f lib/texto-del-duenio.jq   (stdin: JSON del evento)
(.prompt // "" | tostring)
| if test("^\\s*(This session is being continued from a previous conversation|<artifact-content-authored-by-others)") then "" else . end
| gsub("(?<a>^|\\n)<agent-message[^\\n]*[\\s\\S]*?(\\n</agent-message>[ \\t]*(?=\\n|\\z)|\\z)"; "\(.a)")
| gsub("(?<a>^|\\n)\\[SYSTEM NOTIFICATION[^\\n]*(\\n(?!<)[^\\n]+)*"; "\(.a)")
| gsub("(?<a>^|\\n)<task-notification>[\\s\\S]*?(</task-notification>|\\z)"; "\(.a)")
| gsub("<system-reminder>[\\s\\S]*?(</system-reminder>|\\z)"; "")
| gsub("Another Claude session sent a message[:.]?"; "")
