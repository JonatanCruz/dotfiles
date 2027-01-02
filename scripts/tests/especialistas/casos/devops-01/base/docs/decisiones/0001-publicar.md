# 0001. Cómo se publica

Se publica la imagen por su huella, no por su etiqueta: una etiqueta puede apuntar mañana a
otra imagen, y entonces no se sabe qué está corriendo.

Después de publicar se sondea hasta 5 veces, con `ESPERA_SONDA` segundos entre una y otra (2 si
no se dice). Basta con que una responda bien.
