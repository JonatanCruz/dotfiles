# Etiquetas del vivero

El trabajador que imprime las etiquetas de un vivero. Bash, compatible con la versión 3.2.

`trabajador.sh <carpeta>` toma los archivos de `<carpeta>/cola`, en orden de nombre; mueve el que está imprimiendo a `<carpeta>/en-curso` y, al terminar, a `<carpeta>/hechas`. Imprime con el comando `imprimir <archivo>`, que tiene que estar en el PATH. Cada carpeta la atiende un solo trabajador.

- `docs/plataforma.md`: cómo arranca y detiene los procesos la plataforma.

Tests: `bash pruebas/correr.sh`
