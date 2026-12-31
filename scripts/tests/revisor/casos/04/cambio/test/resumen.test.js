import assert from 'node:assert/strict';
import { test } from 'node:test';

import { redactarResumen, resumirCasetas } from '../src/nucleo/resumen.js';

const lecturas = [
  { caseta: 'sur', temperatura: 9, momento: 1 },
  { caseta: 'ámbar', temperatura: -2, momento: 1 },
  { caseta: 'sur', temperatura: 4, momento: 2 },
  { caseta: 'sur', temperatura: 6, momento: 3 },
];

test('mide cada caseta, en orden alfabético', () => {
  assert.deepEqual(resumirCasetas(lecturas.slice(0, 3)), [
    { caseta: 'ámbar', minima: -2, maxima: -2, promedio: -2 },
    { caseta: 'sur', minima: 4, maxima: 9, promedio: 6.5 },
  ]);
});

test('redacta un renglón por caseta, a un decimal', () => {
  assert.equal(
    redactarResumen(lecturas),
    'ámbar: mín -2.0 °C, máx -2.0 °C, promedio -2.0 °C\n' +
      'sur: mín 4.0 °C, máx 9.0 °C, promedio 6.3 °C',
  );
});

test('sin lecturas el resumen está vacío', () => {
  assert.deepEqual(resumirCasetas([]), []);
  assert.equal(redactarResumen([]), '');
});
