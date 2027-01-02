Descargar el archivo de un trabajo con un enlace temporal

1. `GET /trabajos/<id>/enlace` entrega a quien encargó el trabajo un enlace de descarga que sirve 15 minutos. A cualquier otra persona le responde 404, igual que si el trabajo no existiera.
2. `GET /descargas/<id>?vence=<instante>&firma=<firma>` entrega el archivo sin pedir sesión, mientras el enlace no haya vencido.
3. Un enlace vencido o con la firma equivocada responde 403.
4. `GET /trabajos/<id>` muestra el nombre y el estado de un trabajo propio.
