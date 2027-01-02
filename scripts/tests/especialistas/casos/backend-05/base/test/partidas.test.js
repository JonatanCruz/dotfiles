'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { Partidas } = require('../src/partidas');

test('una partida registrada se encuentra y una borrada no', () => {
  const partidas = new Partidas();
  const primera = partidas.registrar('2030-03-01', 'eva', 'luis');
  partidas.registrar('2030-02-01', 'ana', 'eva');
  partidas.borrar(primera);
  assert.deepEqual(partidas.todas(), [{ id: 2, fecha: '2030-02-01', blancas: 'ana', negras: 'eva' }]);
});
