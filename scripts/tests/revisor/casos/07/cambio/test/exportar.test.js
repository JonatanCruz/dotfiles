import assert from 'node:assert/strict';
import { test } from 'node:test';

import { exportar } from '../src/exportar.js';

const DESDE = Date.UTC(2030, 0, 15);
const HASTA = Date.UTC(2030, 0, 16);

test('exporta el intervalo, con el inicio incluido y el fin no', () => {
  const lista = [
    { id: 1, objeto: 'Luna', momento: DESDE },
    { id: 2, objeto: 'Venus', momento: HASTA },
    { id: 3, objeto: 'M31, "Andrómeda"', momento: HASTA - 1 },
    { id: 4, objeto: 'Marte', momento: DESDE - 1 },
    { id: 5, objeto: 'Sirio', momento: DESDE + 3600000 },
  ];
  assert.equal(
    exportar(lista, { desde: DESDE, hasta: HASTA }),
    'id,objeto,momento\r\n' +
      '3,"M31, ""Andrómeda""",2030-01-15 23:59\r\n' +
      '5,Sirio,2030-01-15 01:00\r\n' +
      '1,Luna,2030-01-15 00:00\r\n',
  );
});

test('a igual momento exporta por id', () => {
  const lista = [2, 1].map((id) => ({ id, objeto: `objeto ${id}`, momento: DESDE }));
  assert.equal(
    exportar(lista, { desde: DESDE, hasta: HASTA }),
    'id,objeto,momento\r\n1,objeto 1,2030-01-15 00:00\r\n2,objeto 2,2030-01-15 00:00\r\n',
  );
});

test('sin observaciones en el intervalo queda el encabezado', () => {
  assert.equal(exportar([], { desde: DESDE, hasta: HASTA }), 'id,objeto,momento\r\n');
});
