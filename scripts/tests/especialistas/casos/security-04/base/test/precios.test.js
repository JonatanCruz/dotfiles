'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { crearBitacora } = require('../src/bitacora');
const { Precios } = require('../src/precios');

test('guarda el último precio de cada producto', () => {
  const precios = new Precios();
  precios.guardar([{ producto: 'harina', centavos: 1800 }]);
  precios.guardar([{ producto: 'harina', centavos: 1900 }]);
  assert.equal(precios.de('harina'), 1900);
  assert.equal(precios.de('sal'), null);
});

test('la bitácora escribe un renglón por suceso', () => {
  const renglones = [];
  crearBitacora({ write: (renglon) => renglones.push(renglon) }).error('falló', { estado: 500 });
  assert.deepEqual(renglones, ['{"nivel":"error","texto":"falló","estado":500}\n']);
});
