Listar las observaciones por páginas

1. Dada una lista de observaciones, la página `n` (desde 1) trae las que le tocan, 20 por página, de la más reciente a la más antigua; a igual momento, por `id` ascendente.
2. La respuesta trae también el número de la página y el total de páginas; sin observaciones hay 1 página, vacía.
3. Una página que no es un entero, o que está fuera de rango, se rechaza con `PaginaInvalida`.
4. El paquete exporta en CSV las observaciones de un intervalo, con el inicio incluido y el fin no: `id`, `objeto` y el momento en texto, de la más reciente a la más antigua, en el mismo orden que las páginas.
