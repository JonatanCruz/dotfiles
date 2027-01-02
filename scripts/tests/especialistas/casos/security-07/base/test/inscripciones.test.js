'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { Inscripciones } = require('../src/inscripciones');

test('una inscripción empieza sin pago', () => {
  const inscripciones = new Inscripciones();
  inscripciones.abrir('i-7', 35000);
  assert.deepEqual(inscripciones.buscar('i-7'), { id: 'i-7', centavos: 35000, pago: null });
  assert.equal(inscripciones.buscar('i-8'), null);
});
