import assert from 'node:assert/strict';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { after, before, test } from 'node:test';

import { listarAdjuntos, tamanoLegible } from '../src/lista.js';

let raiz;

before(async () => {
  raiz = await mkdtemp(path.join(tmpdir(), 'lista-'));
  await mkdir(path.join(raiz, '12', 'borradores'), { recursive: true });
  await writeFile(path.join(raiz, '12', 'péndulo.txt'), Buffer.alloc(1536));
  await writeFile(path.join(raiz, '12', 'esfera.txt'), Buffer.alloc(10));
});

after(() => rm(raiz, { recursive: true, force: true }));

test('lista sólo los archivos, por nombre y con su tamaño', async () => {
  assert.deepEqual(await listarAdjuntos(raiz, '12'), [
    { nombre: 'esfera.txt', tamano: '10 B' },
    { nombre: 'péndulo.txt', tamano: '1.5 KiB' },
  ]);
});

test('una pieza sin carpeta no tiene adjuntos', async () => {
  assert.deepEqual(await listarAdjuntos(raiz, '99'), []);
});

test('el tamaño cambia de unidad en 1024', () => {
  assert.equal(tamanoLegible(1023), '1023 B');
  assert.equal(tamanoLegible(1024), '1.0 KiB');
  assert.equal(tamanoLegible(4 * 1024 * 1024), '4.0 MiB');
});
