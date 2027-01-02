# 0001. Un solo formato de error

Toda respuesta de error tiene el cuerpo `{ "error": { "razon": "<razón>", "mensaje": "<texto>" } }`.
La razón sale de la lista de `src/razones.js`.

Una falla propia responde `500` con la razón `interno`. El detalle de la falla no sale en la
respuesta: se escribe con `bitacora.error(texto, error)`.
