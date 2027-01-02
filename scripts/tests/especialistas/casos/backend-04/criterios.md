Volver a intentar los recibos que el correo no aceptó

1. `enviar(recibo, correo, dormir, bitacora)`, en `taller/recibos.py`, vuelve a intentar el envío cuando la falla es pasajera, con esperas entre un intento y otro. Nunca lanza un error del correo.
2. Devuelve el estado en que queda el recibo, que es también el de `recibo.estado`: `enviado`, `rechazado` si el correo no lo va a aceptar, o `pendiente` si se acabaron los intentos.
3. Todo recibo que no queda enviado se anota con `bitacora.warning`, con su folio y el código de la última falla.
