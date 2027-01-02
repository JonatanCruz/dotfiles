'use strict';

const assert = require('node:assert/strict');
const { once } = require('node:events');
const test = require('node:test');
const { crearServidor } = require('../src/servidor');

test('está viva desde que arranca y lista cuando carga el catálogo', async (t) => {
  let terminarCarga;
  const carga = new Promise((resolver) => { terminarCarga = resolver; });
  const grabados = [];
  const servidor = crearServidor({
    cargarCatalogo: () => carga, grabar: async (nombre) => { grabados.push(nombre); },
  });
  servidor.listen(0, '127.0.0.1');
  await once(servidor, 'listening');
  t.after(() => { servidor.closeAllConnections(); servidor.close(); });
  const pedir = async (ruta, opciones) => (
    await fetch(`http://127.0.0.1:${servidor.address().port}${ruta}`, opciones)).status;
  const grabar = () => pedir('/grabados', { method: 'POST', body: 'Eva' });

  assert.deepEqual([await pedir('/viva'), await pedir('/lista'), await grabar()], [200, 503, 503]);
  terminarCarga();
  await carga;
  assert.deepEqual([await pedir('/viva'), await pedir('/lista'), await grabar()], [200, 200, 201]);
  assert.deepEqual(grabados, ['Eva']);
  assert.equal(await pedir('/nada'), 404);
});
