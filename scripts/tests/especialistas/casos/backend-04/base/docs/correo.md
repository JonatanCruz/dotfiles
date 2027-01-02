# El servicio de correo

Cuando no acepta un recibo lanza `FallaDeCorreo`, con un `codigo`:

| Código | Qué pasó |
| --- | --- |
| `direccion` | La dirección no existe. |
| `contenido` | El mensaje no cumple sus reglas. |
| `permiso` | La cuenta del taller no puede mandar. |
| `ocupado` | Recibe demasiados mensajes. Puede traer en `esperar` los segundos que pide antes del siguiente intento; si no, es `None`. |
| `caido` | No está disponible por ahora. |
| `sin_respuesta` | No contestó a tiempo. |
