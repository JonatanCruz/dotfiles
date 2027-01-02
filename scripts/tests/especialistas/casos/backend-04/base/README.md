# Taller de bicicletas

Los recibos de un taller. Python 3, sin dependencias.

- `taller/recibos.py`: el recibo y su envío. `dormir(segundos)` es la espera; en producción, `time.sleep`.
- `taller/correo.py`: las fallas que da el servicio de correo. `correo.mandar(recibo)` no devuelve nada si lo aceptó.
- `docs/correo.md`: qué significa cada falla.
- `docs/decisiones/`: las decisiones del proyecto.

Tests: `python3 -m unittest discover -s pruebas -t .`
