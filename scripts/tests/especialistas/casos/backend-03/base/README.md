# Faro

El servicio de un faro. Node, sin dependencias.

- `src/servidor.js`: las rutas. `crearServidor({ avisos, bitacora, secreto })` devuelve una función asíncrona que recibe `{ metodo, ruta, encabezados, cuerpo }` y responde `{ estado, cuerpo }`. El cuerpo que recibe es un `Buffer`, tal como llegó, y los nombres de `encabezados` van en minúsculas.
- `src/avisos.js`: los avisos guardados.
- `docs/sensor.md`: cómo manda sus avisos el sensor de niebla.
- `docs/decisiones/`: las decisiones del proyecto.

Tests: `node --test`
