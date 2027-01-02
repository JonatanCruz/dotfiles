# Los avisos del banco

Manda un `POST` con JSON por cada pago: `{"pago":"p-88","inscripcion":"i-7","centavos":35000}`.

| Encabezado | Qué trae |
| --- | --- |
| `x-momento` | Cuándo se firmó, en segundos desde 1970. |
| `x-firma` | HMAC-SHA256, en hexadecimal, de `<x-momento>.<cuerpo>`, con la llave del convenio. |

Si no recibe un 2xx lo manda otra vez, firmado de nuevo, hasta por 3 días. El mismo pago puede
llegar más de una vez, también después de un 2xx. El reloj del banco y el nuestro van iguales.
