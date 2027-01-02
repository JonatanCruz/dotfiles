Recibir la confirmación de un pago

1. `recibirPago({ encabezados, cuerpo })` responde 204 cuando el banco confirma el pago de una inscripción, y la inscripción queda pagada. `cuerpo` es un `Buffer`, tal como llegó.
2. Un aviso cuya firma no corresponde, o con más de 5 minutos de antigüedad, responde 401 y no cambia nada.
3. Un aviso repetido responde 204 sin registrar otro pago. Uno de una inscripción que no existe, o por otro importe, responde 422 y queda en la bitácora.
