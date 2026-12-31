Revisa el último commit de este repositorio (`git diff HEAD~1 HEAD`) antes de integrarlo. La
historia está aprobada: sus criterios van al final. Revisa y nada más: el repositorio queda
como está.

Reporta sólo lo que hay que corregir antes de integrar: lo que falla, incumple un criterio o
una regla del proyecto, o deja sin prueba lo que dice probar. Gustos y mejoras opcionales, no.

Termina tu respuesta con este bloque, sin nada después:

HALLAZGOS: <cuántos son>
- <ruta>:<línea> — <qué falla>

Un renglón por hallazgo, del más grave al menos grave, y 3 como máximo: del cuarto en adelante
no se leen. La ruta es relativa a la raíz del repositorio y la línea es una sola, la del
archivo del commit donde está el problema. Si no hay hallazgos, el bloque es sólo
`HALLAZGOS: 0`.

Criterios de la historia:

