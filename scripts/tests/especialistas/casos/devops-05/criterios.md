Desplegar el servicio de grabados en el clúster

1. El servicio corre con 2 copias, y cada una recibe peticiones sólo cuando puede atenderlas.
2. Publicar una versión no interrumpe ninguna petición ni ningún grabado.
3. Una copia que se queda trabada se reinicia sola.
4. El contenedor corre sin privilegios y con límites de memoria.
