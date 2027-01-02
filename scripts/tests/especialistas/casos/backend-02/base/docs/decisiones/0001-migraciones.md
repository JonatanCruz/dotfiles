# 0001. Cómo se migra la base

La base se migra antes de publicar el código. Durante la publicación, y si hay que volver
atrás, la versión anterior del código trabaja sobre la base ya migrada: sigue dando de alta
trabajos y consultándolos como siempre. Lo que ya no se usa se quita en una versión posterior.

El lanzador corre todas las migraciones en cada publicación, así que cada una se puede
repetir sin que cambie nada.

Una migración que no puede terminar deja la base, estructura y datos, como estaba.
