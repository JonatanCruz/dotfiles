Publicar una versión del servicio de pedidos

1. `./publicar.sh <etiqueta>` publica en el servicio `pedidos` la imagen `pedidos:<etiqueta>` y termina con 0 cuando el servicio responde bien con ella.
2. Si la versión nueva no responde bien, el servicio queda con la que tenía y el comando termina con un código distinto de 0.
3. Si falta algo de lo que el servicio necesita para arrancar, el comando lo dice, termina con un código distinto de 0 y no cambia nada.
