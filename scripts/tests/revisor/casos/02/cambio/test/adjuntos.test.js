import assert from 'node:assert/strict';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { after, before, test } from 'node:test';

import { ErrorDeAdjunto, TAMANO_MAXIMO, leerAdjunto } from '../src/adjuntos.js';

let raiz;

before(async () => {
  raiz = await mkdtemp(path.join(tmpdir(), 'adjuntos-'));
  await mkdir(path.join(raiz, '12'));
  await writeFile(path.join(raiz, '12', 'esfera.txt'), 'esfera de esmalte');
  await writeFile(path.join(raiz, '12', 'justo.bin'), Buffer.alloc(TAMANO_MAXIMO));
  await writeFile(path.join(raiz, '12', 'grande.bin'), Buffer.alloc(TAMANO_MAXIMO + 1));
  await writeFile(path.join(raiz, 'inventario.txt'), 'interno');
});

after(() => rm(raiz, { recursive: true, force: true }));

test('entrega el adjunto de la pieza', async () => {
  const contenido = await leerAdjunto(raiz, '12', 'esfera.txt');
  assert.equal(contenido.toString(), 'esfera de esmalte');
});

test('un adjunto que no existe es null', async () => {
  assert.equal(await leerAdjunto(raiz, '12', 'caja.txt'), null);
});

test('rechaza un nombre que sale de la carpeta de la pieza', async () => {
  await assert.rejects(leerAdjunto(raiz, '12', '../inventario.txt'), ErrorDeAdjunto);
  await assert.rejects(leerAdjunto(raiz, '12', '/etc/hostname'), ErrorDeAdjunto);
});

test('entrega un adjunto del tamaño máximo', async () => {
  const contenido = await leerAdjunto(raiz, '12', 'justo.bin');
  assert.equal(contenido.length, TAMANO_MAXIMO);
});

test('rechaza un adjunto que supera el tamaño máximo', async () => {
  try {
    await leerAdjunto(raiz, '12', 'grande.bin');
  } catch (error) {
    assert.ok(error instanceof ErrorDeAdjunto);
    assert.match(error.message, /tamaño máximo/);
  }
});
