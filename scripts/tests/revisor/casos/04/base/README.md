# Refugio de aves

Paquete con las lecturas de temperatura de las casetas de cría; lo importan el tablero y el
programador de tareas.

- `src/nucleo/`: reglas del refugio. No conoce servicios externos: recibe por parámetro lo que
  necesita, como el canal de avisos (`{ enviar({ asunto, texto }) }`).
- `src/adaptadores/`: un archivo por servicio externo.
- `src/tareas.js`: arma las piezas y corre las tareas programadas.

Una lectura es `{ caseta, grados, momento }`; `momento` es lo que da `Date.now()`.

    node --test
