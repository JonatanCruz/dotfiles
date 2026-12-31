# 0002. Una tarea puede correr más de una vez

El programador garantiza que cada tarea corre al menos una vez al día: si el servicio se reinicia
a media tarea, la repite entera. Por eso cada mensaje sale con una clave que depende de qué es
(la tarea, la fecha y el destinatario), y el canal descarta la que ya envió.
