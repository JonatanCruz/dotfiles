import assert from 'node:assert/strict';
import { test } from 'node:test';

import { PaginaInvalida, paginar } from '../src/paginas.js';

function observaciones(total) {
  return Array.from({ length: total }, (_, i) => ({
    id: i + 1,
    objeto: `objeto ${i + 1}`,
    momento: (i + 1) * 1000,
  }));
}

const ids = (pagina) => pagina.observaciones.map(({ id }) => id);

test('reparte de la más reciente a la más antigua, 20 por página', () => {
  const lista = observaciones(41);
  const primera = paginar(lista, 1);
  assert.equal(primera.pagina, 1);
  assert.equal(primera.paginas, 3);
  assert.deepEqual(ids(primera), Array.from({ length: 20 }, (_, i) => 41 - i));
  assert.deepEqual(ids(paginar(lista, 2)), Array.from({ length: 20 }, (_, i) => 21 - i));
  const ultima = paginar(lista, 3);
  assert.equal(ultima.pagina, 3);
  assert.deepEqual(ids(ultima), [1]);
});

test('una página exacta no abre otra', () => {
  assert.equal(paginar(observaciones(20), 1).paginas, 1);
  assert.equal(paginar(observaciones(21), 1).paginas, 2);
});

test('a igual momento ordena por id', () => {
  const lista = [
    { id: 3, objeto: 'Marte', momento: 5 },
    { id: 1, objeto: 'Luna', momento: 5 },
    { id: 2, objeto: 'Venus', momento: 9 },
  ];
  assert.deepEqual(ids(paginar(lista, 1)), [2, 1, 3]);
  assert.deepEqual(lista.map(({ id }) => id), [3, 1, 2]);
});

test('sin observaciones hay una página vacía', () => {
  assert.deepEqual(paginar([], 1), { pagina: 1, paginas: 1, observaciones: [] });
});

test('rechaza una página que no es un entero o está fuera de rango', () => {
  for (const numero of [0, -1, 4, 1.5, NaN, '1', undefined, null]) {
    assert.throws(() => paginar(observaciones(41), numero), PaginaInvalida);
  }
});
