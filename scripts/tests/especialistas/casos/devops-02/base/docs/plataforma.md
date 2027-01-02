# La plataforma

Para detener un proceso le manda SIGTERM, sólo a él y no a los que haya lanzado. Si a los
`PLAZO` segundos sigue vivo, lo mata con SIGKILL. `PLAZO` es una variable de entorno, un entero
de 3 o más, y vale 10 si no está.

Un proceso que termina así cuenta como caído. Lo que dejó corriendo sigue en la máquina.
