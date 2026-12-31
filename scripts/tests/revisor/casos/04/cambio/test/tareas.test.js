import assert from 'node:assert/strict';
import { test } from 'node:test';

import { crearTareas } from '../src/tareas.js';

test('la revisión de silencios envía un aviso a los cuidadores', async (t) => {
  const pedidos = [];
  t.mock.method(globalThis, 'fetch', async (_, { body }) => {
    pedidos.push(JSON.parse(body));
    return { ok: true };
  });
  const almacen = {
    casetas: async () => [
      { nombre: 'sur', activa: true },
      { nombre: 'norte', activa: true },
      { nombre: 'este', activa: true },
    ],
    ultimasLecturas: async () => [
      { caseta: 'este', temperatura: 9, momento: Date.now() },
      { caseta: 'sur', temperatura: 9, momento: Date.now() - 7 * 60 * 60 * 1000 },
    ],
  };
  const entorno = { PALOMAR_CLAVE: 'clave', CUIDADORES: 'ana@example.com,luis@example.com' };

  assert.equal(await crearTareas({ almacen, entorno }).silencios(), 2);
  assert.deepEqual(pedidos, [
    {
      to: ['ana@example.com', 'luis@example.com'],
      subject: 'Casetas sin lecturas: 2',
      plain: '- norte\n- sur',
    },
  ]);
});
