Detener el trabajador de etiquetas sin perder trabajo

1. Al recibir SIGTERM, `trabajador.sh` termina la etiqueta que está imprimiendo, no toma otra y sale con 0. Si no está imprimiendo, sale enseguida.
2. Si la etiqueta en curso no termina a tiempo, la interrumpe y la devuelve a la cola.
3. Al arrancar, vuelve a la cola lo que quedó a medias de una caída anterior.
