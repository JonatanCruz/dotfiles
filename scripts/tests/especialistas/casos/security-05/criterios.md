Pedir piezas en préstamo según el puesto de cada quien

1. `POST /prestamos` registra que una persona del museo pide una pieza. Responde 201, o 404 si la pieza no existe.
2. Un guía puede ver piezas; un restaurador, además, pedirlas; un curador, además, retirarlas con `DELETE /piezas/<clave>`, que responde 204. Quien no puede recibe 403.
3. Cada persona puede pedir 5 piezas al día; de la sexta en adelante recibe 429. Sólo cuentan los préstamos que se registraron.
