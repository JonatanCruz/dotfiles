import assert from 'node:assert/strict';
import { test } from 'node:test';

import { PiezaInvalida, validarId } from '../src/piezas.js';

test('acepta un id numérico', () => {
  assert.equal(validarId('12'), '12');
});

test('rechaza un id que no es numérico', () => {
  assert.throws(() => validarId('../12'), PiezaInvalida);
});
