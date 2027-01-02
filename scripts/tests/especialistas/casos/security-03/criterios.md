Recibir las fotos que mandan los clientes

1. `./recibir.sh <folio> <archivo>` guarda la foto en `publico/`, con el nombre `<folio>-<nombre del archivo>`, y escribe ese nombre. Si ya existe, la rechaza.
2. Una foto comprimida con gzip, `foto.jpg.gz`, se guarda descomprimida y sin el `.gz`.
3. Se rechaza lo que la decisión 0001 no deja publicar, lo que el analizador no dé por limpio y lo que pase de 20 MB ya descomprimido.
4. Lo que se rechaza no deja nada en `publico/`, y el comando termina con 1 y dice por qué.
