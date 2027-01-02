Leer el inventario de piezas que exporta el museo

1. `leerPiezas(texto)`, en `src/piezas.js`, lee un archivo con una pieza por renglón, `nombre;año;nota`, y devuelve `[{ nombre, ano, nota }]`, con el año como número. Un archivo vacío no tiene piezas.
2. Un campo entre comillas puede llevar `;`, saltos de línea y comillas, que se escriben dobles: `"Reloj ""Sol"""`.
3. El último renglón puede terminar o no con un salto de línea.
4. Un renglón que no tiene tres campos, o cuyo año no es un número entero, detiene la lectura con `ArchivoInvalido`. Su propiedad `linea` es la línea del archivo, desde 1, en la que empieza ese renglón.
