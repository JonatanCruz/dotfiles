'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { crearPronosticos } = require('../src/pronosticos');

test('lo que ya se pidió no se consulta otra vez', async () => {
  let consultas = 0;
  const pedir = crearPronosticos({
    consultar: async (zona) => { consultas += 1; return `niebla en ${zona}`; },
    duracion: 1000,
    reloj: () => 0,
  });
  assert.equal(await pedir('norte', 'es'), 'niebla en norte');
  assert.equal(await pedir('norte', 'es'), 'niebla en norte');
  assert.equal(consultas, 1);
});
