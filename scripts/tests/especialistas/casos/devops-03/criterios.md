Quitar los respaldos viejos de las partidas

1. `./rotar.sh <carpeta>` deja en la carpeta los respaldos más recientes que pide la decisión del proyecto y borra los demás. Termina con 0.
2. No borra nada, y termina con un código distinto de 0, si el respaldo más reciente no se puede restaurar.
3. Lo que hay en la carpeta y no es un respaldo no se toca.
4. Si ya hay otra rotación de la misma carpeta en marcha, termina con 75 sin hacer nada.
