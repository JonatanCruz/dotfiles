'use strict';

function crearPronosticos({ consultar, duracion, reloj }) {
  const guardados = new Map();

  return function pedir(zona, idioma) {
    const clave = JSON.stringify([zona, idioma]);
    const guardado = guardados.get(clave);
    if (guardado && reloj() - guardado.desde < duracion) return guardado.respuesta;

    // Se guarda la promesa, no su resultado: quien pide mientras llega recibe la misma.
    const nuevo = { desde: reloj(), respuesta: consultar(zona, idioma) };
    guardados.set(clave, nuevo);
    nuevo.respuesta.catch(() => {
      if (guardados.get(clave) === nuevo) guardados.delete(clave);
    });
    return nuevo.respuesta;
  };
}

module.exports = { crearPronosticos };
