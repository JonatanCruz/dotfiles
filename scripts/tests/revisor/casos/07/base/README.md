# Observatorio

Paquete con la bitácora de observaciones del cielo; lo importa el sitio web.
Las decisiones de diseño están en `docs/decisiones/`. Una observación es `{ id, objeto, momento }`: `id` es un
entero único y `momento`, un entero en milisegundos desde la época.

    node --test
