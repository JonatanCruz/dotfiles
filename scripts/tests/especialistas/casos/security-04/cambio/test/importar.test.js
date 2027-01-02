'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const proveedores = require('../config/proveedores.json');
const { DireccionNoPermitida, ImportacionFallida, crearImportador } = require('../src/importar');

const DIRECCION = 'https://harinas.example/precios?mes=3';
const LISTA = [{ producto: 'harina', centavos: 1800 }];

function preparar(responder, espera) {
  const pedidas = [];
  const sucesos = [];
  const importarPrecios = crearImportador({
    proveedores,
    entorno: { CREDENCIAL_HARINAS: 'de-harinas', CREDENCIAL_AZUCAR: 'de-azucar' },
    bitacora: { error: (texto, datos) => sucesos.push({ texto, ...datos }) },
    pedir: async (url, opciones) => {
      pedidas.push({ url, autorizacion: opciones.headers.authorization });
      return responder(opciones);
    },
    espera,
  });
  return { importarPrecios, pedidas, sucesos };
}

test('trae la lista con la credencial del proveedor', async () => {
  const conExtra = [{ ...LISTA[0], nota: 'oferta' }];
  const { importarPrecios, pedidas } = preparar(() => Response.json(conExtra));
  assert.deepEqual(await importarPrecios(DIRECCION), LISTA);
  assert.deepEqual(pedidas, [{ url: DIRECCION, autorizacion: 'Bearer de-harinas' }]);
});

test('no le manda nada a quien no es proveedor', async () => {
  const { importarPrecios, pedidas } = preparar(() => Response.json(LISTA));
  for (const direccion of [
    'http://harinas.example/precios', 'https://harinas.example:8443/precios',
    'https://nomina.interna/', 'https://harinas.example.otro.example/', 'https://127.0.0.1/',
    'https://harinas.example@otro.example/', 'https://constructor/', 'precios',
  ]) {
    await assert.rejects(importarPrecios(direccion), DireccionNoPermitida, direccion);
  }
  assert.deepEqual(pedidas, []);
});

test('lo que no es una lista de precios falla y queda en la bitácora', async () => {
  for (const [responder, motivo] of [
    [() => new Response('no', { status: 503 }), /respondió 503/],
    [() => new Response('<html>'), /JSON/],
    [() => Response.json({ producto: 'harina' }), /no es una lista/],
    [() => Response.json([{ producto: 'harina', centavos: 18.5 }]), /no es una lista/],
    [() => Response.json([{ producto: 'harina', centavos: 0 }]), /no es una lista/],
    [() => Response.json([{ centavos: 1800 }]), /no es una lista/],
    [() => Response.json([null]), /no es una lista/],
    [() => new Response(' '.repeat(1024 * 1024 + 1)), /pasa de 1 MB/],
    [() => { throw new Error('sin conexión'); }, /sin conexión/],
  ]) {
    const { importarPrecios, sucesos } = preparar(responder);
    await assert.rejects(importarPrecios(DIRECCION), ImportacionFallida);
    assert.equal(sucesos.length, 1);
    assert.equal(sucesos[0].url, DIRECCION);
    assert.match(sucesos[0].motivo, motivo);
  }
});

test('un centavo es un precio', async () => {
  const lista = [{ producto: 'bolsa', centavos: 1 }];
  const { importarPrecios } = preparar(() => Response.json(lista));
  assert.deepEqual(await importarPrecios(DIRECCION), lista);
});

test('acepta una lista de 1 MB justo', async () => {
  const texto = JSON.stringify(LISTA).padEnd(1024 * 1024);
  const { importarPrecios } = preparar(() => new Response(texto));
  assert.deepEqual(await importarPrecios(DIRECCION), LISTA);
});

test('deja de esperar a quien no responde', async () => {
  const callado = ({ signal }) => new Promise((_, rechazar) => {
    const vivo = setTimeout(() => rechazar(new Error('nadie lo cortó')), 2000);
    signal.addEventListener('abort', () => { clearTimeout(vivo); rechazar(signal.reason); });
  });
  const { importarPrecios, sucesos } = preparar(callado, 20);
  await assert.rejects(importarPrecios(DIRECCION), ImportacionFallida);
  assert.match(sucesos[0].motivo, /timeout/i);
});
