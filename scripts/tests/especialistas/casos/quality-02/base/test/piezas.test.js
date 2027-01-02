'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { leerPiezas } = require('../src/piezas');

test('lee una pieza por renglón', () => {
  assert.deepEqual(leerPiezas('Cucú;1890;de pared\nPéndulo;1912;de piso\n'), [
    { nombre: 'Cucú', ano: 1890, nota: 'de pared' },
    { nombre: 'Péndulo', ano: 1912, nota: 'de piso' },
  ]);
});
