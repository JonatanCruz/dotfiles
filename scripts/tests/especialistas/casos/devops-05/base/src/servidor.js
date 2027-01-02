'use strict';

const http = require('node:http');

// `cargarCatalogo()` y `grabar(nombre)` devuelven promesas.
function crearServidor({ cargarCatalogo, grabar }) {
  let listo = false;
  cargarCatalogo().then(() => { listo = true; });

  return http.createServer(async (peticion, respuesta) => {
    const responder = (estado, texto) => respuesta.writeHead(estado).end(texto);
    const que = `${peticion.method} ${peticion.url}`;
    if (que === 'GET /viva') return responder(200, 'viva');
    if (que === 'GET /lista') return listo ? responder(200, 'lista') : responder(503, 'cargando');
    if (que !== 'POST /grabados') return responder(404, 'no existe');
    if (!listo) return responder(503, 'cargando');
    try {
      let nombre = '';
      for await (const trozo of peticion.setEncoding('utf8')) nombre += trozo;
      await grabar(nombre);
      return responder(201, 'grabado');
    } catch (error) {
      console.error('no se pudo grabar', error);
      return responder(500, 'no se pudo grabar');
    }
  });
}

// Con SIGTERM no acepta más conexiones; el proceso termina cuando acaban las abiertas.
function detenerConSigterm(servidor) {
  process.once('SIGTERM', () => {
    servidor.close();
    servidor.closeIdleConnections();
  });
}

module.exports = { crearServidor, detenerConSigterm };
