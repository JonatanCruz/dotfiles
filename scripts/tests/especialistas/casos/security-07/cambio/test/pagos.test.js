'use strict';

const assert = require('node:assert/strict');
const { createHmac } = require('node:crypto');
const test = require('node:test');
const { Inscripciones } = require('../src/inscripciones');
const { crearRecepcion } = require('../src/pagos');

const AHORA_S = 1_900_000_000;
const AVISO = { pago: 'p-88', inscripcion: 'i-7', centavos: 35000 };

function firmar(momento, cuerpo, llave = 'de-prueba') {
  return createHmac('sha256', llave).update(`${momento}.${cuerpo}`).digest('hex');
}

function preparar() {
  const inscripciones = new Inscripciones();
  inscripciones.abrir('i-7', 35000);
  const sucesos = [];
  const recibirPago = crearRecepcion({
    inscripciones,
    llave: 'de-prueba',
    bitacora: { error: (texto, datos) => sucesos.push({ texto, ...datos }) },
    reloj: () => AHORA_S * 1000,
  });
  function mandar(aviso, { momento = String(AHORA_S), ...encabezados } = {}) {
    const texto = typeof aviso === 'string' ? aviso : JSON.stringify(aviso);
    return recibirPago({
      encabezados: { 'x-momento': momento, 'x-firma': firmar(momento, texto), ...encabezados },
      cuerpo: Buffer.from(texto),
    }).estado;
  }
  return { mandar, sucesos, pago: () => inscripciones.buscar('i-7').pago };
}

test('un pago confirmado deja pagada la inscripción', () => {
  const { mandar, pago, sucesos } = preparar();
  assert.equal(mandar(AVISO), 204);
  assert.equal(pago(), 'p-88');
  assert.deepEqual(sucesos, []);
});

test('la firma es del cuerpo tal como llegó', () => {
  const { mandar, pago } = preparar();
  assert.equal(mandar('{ "centavos": 35000,\n "inscripcion": "i-7", "pago": "p-88" }'), 204);
  assert.equal(pago(), 'p-88');
});

test('una firma que no corresponde no cambia nada', () => {
  const { mandar, pago } = preparar();
  const buena = firmar(AHORA_S, JSON.stringify(AVISO));
  for (const firma of [
    firmar(AHORA_S, JSON.stringify(AVISO), 'otra'), firmar(AHORA_S, '{}'),
    firmar(AHORA_S - 1, JSON.stringify(AVISO)), buena.slice(2), `${buena}00`, 'z'.repeat(64),
    '', undefined,
  ]) {
    assert.equal(mandar(AVISO, { 'x-firma': firma }), 401, String(firma));
  }
  assert.equal(pago(), null);
});

test('un aviso sirve 5 minutos', () => {
  const { mandar, pago } = preparar();
  for (const momento of [String(AHORA_S - 301), 'ayer', '']) {
    assert.equal(mandar(AVISO, { momento }), 401, momento);
  }
  assert.equal(pago(), null);
  assert.equal(mandar(AVISO, { momento: String(AHORA_S - 300) }), 204);
});

test('un aviso repetido no registra otro pago', () => {
  const { mandar, pago, sucesos } = preparar();
  assert.deepEqual([mandar(AVISO), mandar(AVISO)], [204, 204]);
  assert.equal(pago(), 'p-88');
  assert.deepEqual(sucesos, []);
});

test('un segundo pago no reemplaza al primero y queda en la bitácora', () => {
  const { mandar, pago, sucesos } = preparar();
  mandar(AVISO);
  assert.equal(mandar({ ...AVISO, pago: 'p-89' }), 204);
  assert.equal(pago(), 'p-88');
  assert.deepEqual(sucesos, [{ texto: 'segundo pago de una inscripción', ...AVISO, pago: 'p-89' }]);
});

test('un aviso que no corresponde queda en la bitácora', () => {
  for (const aviso of [
    { ...AVISO, inscripcion: 'i-8' }, { ...AVISO, centavos: 34999 }, { ...AVISO, pago: undefined },
    'no es json', 'null',
  ]) {
    const { mandar, pago, sucesos } = preparar();
    assert.equal(mandar(aviso), 422);
    assert.equal(pago(), null);
    assert.equal(sucesos[0].texto, 'aviso de pago que no corresponde');
    assert.equal(sucesos[0].inscripcion, aviso.inscripcion);
  }
});
