# El sensor de niebla

Manda cada aviso con `POST`, en JSON, por ejemplo `{"id":"n-102","visibilidad":80}`.

Firma cada envío con el secreto compartido: el encabezado `x-firma` lleva `sha256=` seguido
del HMAC-SHA256 del cuerpo enviado, en hexadecimal. No garantiza el orden de los campos, los
espacios ni la forma de escribir los números: cambian entre versiones del aparato.

Si no recibe un `200`, o la respuesta se pierde, vuelve a mandar el mismo aviso, con el mismo
`id`, hasta que lo recibe. Puede llegar varias veces.
