Apartar macetas de varios lotes en una sola operación

1. `apartar(conexion, folio, cliente, renglones)`, en `vivero/apartados.py`, aparta para un cliente las macetas de una lista de pares `(lote, cantidad)` y devuelve lo mismo que `consultar(conexion, folio)`.
2. Nunca se aparta más de lo que un lote tiene disponible: si a algún renglón no le alcanza, o su lote no existe, se lanza `SinExistencia`.
3. Una cantidad que no es de al menos una maceta se rechaza con `CantidadInvalida`.
4. Un apartado se hace completo o no se hace.
