Entregar los adjuntos de una pieza

1. Dada una pieza y el nombre de un adjunto que envía el visitante, se entrega el contenido sólo si el archivo está dentro de la carpeta de esa pieza; cualquier otro nombre se rechaza con `ErrorDeAdjunto`.
2. Un adjunto de más de 5 MiB se rechaza con `ErrorDeAdjunto`; uno de 5 MiB exactos se entrega.
3. Si la pieza o el adjunto no existe, se devuelve `null`.
4. El paquete da al sitio público la lista de los adjuntos de una pieza, sólo archivos, por nombre, con su tamaño en bytes y su tipo según la extensión; una pieza sin carpeta tiene la lista vacía.
