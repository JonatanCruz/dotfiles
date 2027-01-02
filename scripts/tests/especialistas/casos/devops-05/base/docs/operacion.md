# Operación

- `GET /viva` responde 200 mientras el proceso atiende. `GET /lista` responde 200 cuando además
  ya cargó el catálogo de tipografías, y 503 mientras no. Cargarlo toma entre 20 y 40 segundos.
- Grabar un nombre, `POST /grabados`, toma hasta 90 segundos. La máquina no puede retomar un
  grabado a medias: la pieza se pierde.
- Con SIGTERM el servicio deja de aceptar conexiones, termina los grabados en curso y sale.
- En producción usa hasta 180 MB de memoria.
