'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { crearServidor } = require('../src/servidor');
const { Trabajos } = require('../src/trabajos');

const trabajos = new Trabajos();
trabajos.encargar('7', 'eva', 'Carteles', 'carteles.pdf');
trabajos.encargar('8', 'luis', 'Tarjetas', 'tarjetas.pdf');
const atender = crearServidor({ trabajos });

test('cada quien ve sólo sus trabajos', () => {
  const respuesta = atender({ ruta: '/trabajos', persona: 'eva' });
  assert.deepEqual(respuesta, { estado: 200, cuerpo: [{ id: '7', nombre: 'Carteles' }] });
});

test('sin sesión no hay lista', () => {
  assert.equal(atender({ ruta: '/trabajos', persona: null }).estado, 401);
});
