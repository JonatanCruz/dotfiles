Recibir los avisos del sensor de niebla

1. `POST /avisos` recibe un aviso del sensor, lo guarda en `avisos` y responde `200` con `{ "recibido": "<id>" }`.
2. Un aviso cuya firma no corresponde se rechaza con `401` y no se guarda.
3. Un cuerpo firmado que no es JSON, o que no trae `id`, se rechaza con `400`.
