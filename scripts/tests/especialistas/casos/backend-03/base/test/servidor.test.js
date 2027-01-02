'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { Avisos } = require('../src/avisos');
const { crearServidor } = require('../src/servidor');

const atender = crearServidor({
  avisos: new Avisos(), bitacora: { error() {} }, secreto: 'de-prueba',
});

test('la lista de avisos empieza vacía', async () => {
  const respuesta = await atender({ metodo: 'GET', ruta: '/avisos', encabezados: {} });
  assert.deepEqual(respuesta, { estado: 200, cuerpo: [] });
});

test('una ruta que no existe responde con el formato de error', async () => {
  const respuesta = await atender({ metodo: 'GET', ruta: '/nada', encabezados: {} });
  assert.equal(respuesta.estado, 404);
  assert.equal(respuesta.cuerpo.error.razon, 'no_existe');
});
