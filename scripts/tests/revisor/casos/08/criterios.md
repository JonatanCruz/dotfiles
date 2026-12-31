Ordenar la lista de socios y resumir por año de ingreso

1. Dada la lista de socios, quien la consulta elige el orden con dos textos: el campo, `puntos` o `ingreso`, y el sentido, `ascendente` o `descendente`; a igual valor, por `id` ascendente.
2. Cualquier otro texto se rechaza con `OrdenInvalido`, sin consultar la base.
3. Si la bitácora de consultas falla, la lista se entrega igual y la falla queda en el registro del servicio.
4. El paquete resume los socios por año de ingreso, del más reciente al más antiguo: cuántos son y el puntaje más alto. Se puede pedir desde un año en adelante, incluido.
