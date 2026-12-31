import assert from 'node:assert/strict';
import { test } from 'node:test';

import { Bitacora } from '../src/bitacora.js';

test('devuelve lo registrado', () => {
  const bitacora = new Bitacora();
  bitacora.registrar({ id: 1, objeto: 'Luna', momento: 10 });
  assert.deepEqual(bitacora.todas(), [{ id: 1, objeto: 'Luna', momento: 10 }]);
});
