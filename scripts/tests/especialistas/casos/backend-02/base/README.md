# Imprenta

Trabajos de una imprenta y su precio. Python 3, sin dependencias; los datos van en SQLite.

- `imprenta/trabajos.py`: alta y consulta de trabajos.
- `imprenta/migraciones/`: un archivo por cambio de la base, `mNNN_<nombre>.py`, con `aplicar(conexion)`. `migrar(conexion)` las corre en orden.
- `docs/decisiones/`: las decisiones del proyecto.

El precio se captura con punto decimal y hasta dos decimales: `1250.50`, `7`, `0.5`.

Tests: `python3 -m unittest discover -s pruebas -t .`
