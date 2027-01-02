Buscar plantas por nombre, luz y precio

1. `buscar(conexion, filtros, orden)` devuelve las plantas que cumplen todos los filtros que se mandan: `nombre` (lo contiene, sin distinguir mayúsculas de la A a la Z), `luz` (igual) y `precio_maximo` (en centavos, incluido). Sin filtros, todas.
2. `orden` es `nombre`, `precio` o uno de ellos con `-` delante, para el orden inverso. Si no se manda, por `nombre`. A igual valor, por `id`.
3. Un filtro o un orden que no existe se rechaza con `BusquedaInvalida`.
4. Los caracteres `%` y `_` en `nombre` se buscan como cualquier otro.
