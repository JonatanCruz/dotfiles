# Club de ajedrez

Las cuentas de los socios de un club. Python 3, sin dependencias.

- `club/cuentas.py`: las cuentas, sus contraseñas y sus sesiones.
- `club/rutas.py`: lo que se ofrece por la web. Cada función devuelve `(estado, cuerpo)`.
- `docs/decisiones/`: las decisiones del proyecto.

Tests: `python3 -m unittest discover -s pruebas -t .`
