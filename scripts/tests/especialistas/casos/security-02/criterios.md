Recuperar la entrada a una cuenta del club

1. `pedir_recuperacion(correo)` manda a la cuenta con ese correo un enlace para cambiar su contraseña. El enlace sirve 30 minutos.
2. `recuperar(codigo, nueva)` cambia la contraseña de la cuenta y cierra sus sesiones abiertas. Un código sirve para un solo cambio.
3. Un código desconocido o vencido responde 400, y una contraseña de menos de 12 caracteres, 422, sin cambiar nada.
