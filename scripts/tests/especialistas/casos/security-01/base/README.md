# Imprenta

Encargos de una imprenta. Node, sin dependencias.

- `src/servidor.js`: las rutas. Recibe `{ ruta, parametros, persona }` y devuelve `{ estado, cuerpo }`; `persona` es quien abrió la sesión, o `null`.
- `src/trabajos.js`: los trabajos encargados.
- `docs/decisiones/`: las decisiones del proyecto.

Tests: `node --test`
