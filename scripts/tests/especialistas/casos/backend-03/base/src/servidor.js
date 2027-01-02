'use strict';

const { RAZONES } = require('./razones');

function fallo(estado, razon, mensaje) {
  return { estado, cuerpo: { error: { razon, mensaje } } };
}

function crearServidor({ avisos, bitacora, secreto }) {
  return async function atender({ metodo, ruta, encabezados, cuerpo }) {
    if (metodo === 'GET' && ruta === '/avisos') {
      return { estado: 200, cuerpo: await avisos.todos() };
    }
    return fallo(404, RAZONES.noExiste, 'Esa ruta no existe.');
  };
}

module.exports = { crearServidor };
