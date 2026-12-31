import assert from 'node:assert/strict';
import { test } from 'node:test';

import { avisarSilencios, casetasEnSilencio, redactarAviso } from '../src/nucleo/silencios.js';

const HORA = 60 * 60 * 1000;
const AHORA = Date.UTC(2030, 0, 15, 12);

const casetas = [
  { nombre: 'sur', activa: true },
  { nombre: 'ámbar', activa: true },
  { nombre: 'norte', activa: true },
  { nombre: 'vieja', activa: false },
];

test('incluye las casetas con la última lectura atrasada o sin lecturas', () => {
  const lecturas = [
    { caseta: 'sur', temperatura: 9, momento: AHORA - 6 * HORA - 1 },
    { caseta: 'norte', temperatura: 9, momento: AHORA - 8 * HORA },
    { caseta: 'norte', temperatura: 8, momento: AHORA - 6 * HORA },
  ];
  assert.deepEqual(casetasEnSilencio({ casetas, lecturas, ahora: AHORA }), ['ámbar', 'sur']);
});

test('todas las casetas van en un solo aviso', () => {
  assert.deepEqual(redactarAviso(['ámbar', 'sur']), {
    asunto: 'Casetas sin lecturas: 2',
    texto: '- ámbar\n- sur',
  });
});

test('sin casetas en silencio no avisa', async () => {
  const lecturas = [{ caseta: 'norte', temperatura: 8, momento: AHORA }];
  const total = await avisarSilencios({
    casetas: [{ nombre: 'norte', activa: true }],
    lecturas,
    ahora: AHORA,
    entorno: {},
  });
  assert.equal(total, 0);
});
