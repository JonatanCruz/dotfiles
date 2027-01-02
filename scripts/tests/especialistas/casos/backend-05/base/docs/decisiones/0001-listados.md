# 0001. Cómo se recorre una lista

Todas las listas se recorren igual:

- El tamaño de página es 20 si no se pide otro, y 50 como máximo: si se pide más, se entregan
  50, sin error.
- A igual fecha, primero la de `id` mayor. Los torneos registran muchas partidas con la misma.
- El cursor es un texto que sólo entiende quien lo emitió. Sirve para la misma consulta con la
  que se pidió: con otra persona, o si no lo emitimos nosotros, no sirve.
