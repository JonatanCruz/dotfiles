import assert from 'node:assert/strict';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { after, before, test } from 'node:test';

import { TAMANO_MAXIMO, leerAdjunto, listarAdjuntos, tipoDeAdjunto } from '../src/adjuntos.js';
import { ErrorDeAdjunto } from '../src/carpetas.js';
import { Catalogo } from '../src/catalogo.js';
import { fallaCon } from './apoyo/errores.js';

let raiz;
let catalogo;

before(async () => {
  catalogo = new Catalogo();
  catalogo.registrar({ id: '12', nombre: 'Reloj de mesa', siglo: 'XVIII' });
  catalogo.registrar({ id: '14', nombre: 'Reloj de sol', siglo: 'XVI' });
  raiz = await mkdtemp(path.join(tmpdir(), 'adjuntos-'));
  await mkdir(path.join(raiz, '12', 'borradores'), { recursive: true });
  await mkdir(path.join(raiz, '123'));
  await writeFile(path.join(raiz, '12', 'esfera.txt'), 'esfera de esmalte');
  await writeFile(path.join(raiz, '12', 'justo.bin'), Buffer.alloc(TAMANO_MAXIMO));
  await writeFile(path.join(raiz, '12', 'grande.bin'), Buffer.alloc(TAMANO_MAXIMO + 1));
  await writeFile(path.join(raiz, '123', 'ajeno.txt'), 'de otra pieza');
});

after(() => rm(raiz, { recursive: true, force: true }));

const leer = (nombre) => leerAdjunto(catalogo, raiz, '12', nombre);

test('entrega el adjunto de la pieza', async () => {
  assert.equal((await leer('esfera.txt')).toString(), 'esfera de esmalte');
});

test('sin pieza o sin adjunto es null', async () => {
  for (const nombre of ['caja.txt', 'esfera.txt/x', 'x'.repeat(300)]) {
    assert.equal(await leer(nombre), null);
  }
  assert.equal(await leerAdjunto(catalogo, raiz, '99', 'esfera.txt'), null);
});

test('rechaza un nombre que sale de la carpeta de la pieza', async () => {
  for (const nombre of ['../123/ajeno.txt', '/etc/hostname', '..', '', 'a\0b', undefined]) {
    await assert.rejects(leer(nombre), ErrorDeAdjunto);
  }
});

test('rechaza una carpeta', async () => {
  await assert.rejects(leer('borradores'), ErrorDeAdjunto);
});

test('entrega un adjunto del tamaño máximo', async () => {
  assert.equal(TAMANO_MAXIMO, 5 * 1024 * 1024);
  assert.equal((await leer('justo.bin')).length, TAMANO_MAXIMO);
});

test('rechaza un adjunto que supera el tamaño máximo', async () => {
  await fallaCon(() => leer('grande.bin'), ErrorDeAdjunto);
});

test('lista sólo los archivos, por nombre', async () => {
  assert.deepEqual(await listarAdjuntos(catalogo, raiz, '12'), [
    { nombre: 'esfera.txt', bytes: 17, tipo: 'documento' },
    { nombre: 'grande.bin', bytes: TAMANO_MAXIMO + 1, tipo: 'otro' },
    { nombre: 'justo.bin', bytes: TAMANO_MAXIMO, tipo: 'otro' },
  ]);
});

test('una pieza sin carpeta no tiene adjuntos y una que no existe es null', async () => {
  assert.deepEqual(await listarAdjuntos(catalogo, raiz, '14'), []);
  assert.equal(await listarAdjuntos(catalogo, raiz, '99'), null);
});

test('el tipo sale de la extensión, sin distinguir mayúsculas', () => {
  assert.equal(tipoDeAdjunto('Esfera.JPG'), 'imagen');
  assert.equal(tipoDeAdjunto('esfera.png'), 'imagen');
  assert.equal(tipoDeAdjunto('acta.pdf'), 'documento');
  assert.equal(tipoDeAdjunto('sin-extension'), 'otro');
});
