# Qué trae una petición

Todas las peticiones entran por la portería, que comprueba la sesión y las pasa al servicio:

| Campo | Qué es |
| --- | --- |
| `metodo`, `ruta`, `datos` | Lo que se pide. |
| `origen` | La dirección de quien se conecta al servicio. |
| `persona` | El número de empleado de quien abrió la sesión. |
| `puesto` | Su puesto, como está en la nómina. |

La nómina es de otra área: agrega y cambia puestos sin avisar. Un puesto que no conocemos no
puede hacer nada.
