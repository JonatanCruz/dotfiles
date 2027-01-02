# 0001. Cómo se reintenta

Cuatro intentos en total. Entre uno y otro se espera 1, 2 y 4 segundos, o lo que pida el otro
servicio si es más.

Lo que va a fallar siempre igual no se reintenta. Lo que se quedó sin intentos no se pierde:
queda pendiente, y el proceso de la noche lo toma otra vez.
