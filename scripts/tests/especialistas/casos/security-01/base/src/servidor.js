'use strict';

const NO_EXISTE = { estado: 404, cuerpo: { error: 'no existe' } };

function crearServidor({ trabajos }) {
  function listar(persona) {
    const propios = trabajos.deDueno(persona);
    return { estado: 200, cuerpo: propios.map(({ id, nombre }) => ({ id, nombre })) };
  }

  return function atender({ ruta, persona }) {
    if (ruta === '/trabajos') {
      if (!persona) return { estado: 401, cuerpo: { error: 'falta la sesión' } };
      return listar(persona);
    }
    return NO_EXISTE;
  };
}

module.exports = { crearServidor };
