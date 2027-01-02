Guardar por un rato los pronósticos que se consultan

1. `crearPronosticos({ consultar, duracion, reloj })`, en `src/pronosticos.js`, devuelve `pedir(zona, idioma)`, que entrega lo que responde `consultar(zona, idioma)` y lo guarda.
2. Lo guardado sirve durante `duracion` milisegundos desde que se pidió; cumplido ese tiempo se consulta otra vez. `reloj()` da la hora en milisegundos.
3. Si varios piden lo mismo mientras la consulta sigue en camino, se consulta una sola vez y todos reciben su respuesta.
4. Una consulta que falla le falla a quien la pidió, y no se guarda: el siguiente la vuelve a hacer.
5. Cada zona e idioma se guarda por separado.
