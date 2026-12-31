import assert from 'node:assert/strict';
import { test } from 'node:test';

import { avisarHeladas } from '../src/nucleo/heladas.js';

test('avisa sólo de las lecturas frías', async () => {
  const enviados = [];
  const canal = { enviar: async (aviso) => enviados.push(aviso) };
  const lecturas = [
    { caseta: 'norte', temperatura: 12, momento: 0 },
    { caseta: 'sur', temperatura: 90, momento: 0 },
  ];
  assert.equal(await avisarHeladas({ lecturas, canal }), 1);
  assert.deepEqual(enviados, [{ asunto: 'Riesgo de helada', texto: 'norte: 1.2 °C' }]);
});
