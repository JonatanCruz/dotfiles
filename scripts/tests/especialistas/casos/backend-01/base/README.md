# Vivero

Lotes de macetas y apartados de un vivero. Python 3, sin dependencias; los datos van en SQLite.

- `vivero/base.py`: abre la base y crea las tablas.
- `vivero/lotes.py`: lotes y lo que tienen disponible.
- `vivero/apartados.py`: consulta de apartados.
- `docs/decisiones/`: las decisiones del proyecto.

Tests: `python3 -m unittest discover -s pruebas -t .`
