# Museo de relojes

Las piezas de un museo. Python 3, sin dependencias.

- `museo/piezas.py`: las piezas.
- `museo/servicio.py`: las rutas. `Servicio.atender(peticion)` devuelve `(estado, cuerpo)`.
- `docs/peticiones.md`: qué trae una petición.

Tests: `python3 -m unittest discover -s pruebas -t .`
