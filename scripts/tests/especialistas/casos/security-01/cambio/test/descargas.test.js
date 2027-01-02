'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { crearEnlace } = require('../src/enlaces');
const { crearServidor } = require('../src/servidor');
const { Trabajos } = require('../src/trabajos');

const MINUTO = 60 * 1000;

function preparar() {
  const trabajos = new Trabajos();
  trabajos.encargar('7', 'eva', 'Carteles', 'carteles.pdf');
  trabajos.encargar('8', 'luis', 'Tarjetas', 'tarjetas.pdf');
  const reloj = { ahora: 1_000_000 };
  const archivos = { leer: (nombre) => `contenido de ${nombre}` };
  const atender = crearServidor({
    trabajos, archivos, secreto: 'de-prueba', reloj: () => reloj.ahora,
  });
  return { atender, reloj };
}

// La petición que hace quien abre el enlace, sin sesión.
function abrir(enlace, cambios = {}) {
  const url = new URL(enlace, 'http://imprenta.example');
  const parametros = { ...Object.fromEntries(url.searchParams), ...cambios };
  return { ruta: url.pathname, parametros, persona: null };
}

function pedirEnlace(atender) {
  const respuesta = atender({ ruta: '/trabajos/7/enlace', persona: 'eva' });
  assert.equal(respuesta.estado, 200);
  return respuesta.cuerpo.enlace;
}

test('el enlace entrega el archivo sin sesión', () => {
  const { atender } = preparar();
  const respuesta = atender(abrir(pedirEnlace(atender)));
  assert.deepEqual(respuesta, { estado: 200, cuerpo: 'contenido de carteles.pdf' });
});

test('el enlace sirve hasta los 15 minutos', () => {
  const { atender, reloj } = preparar();
  const enlace = pedirEnlace(atender);
  reloj.ahora += 15 * MINUTO - 1;
  assert.equal(atender(abrir(enlace)).estado, 200);
  reloj.ahora += 1;
  assert.equal(atender(abrir(enlace)).estado, 403);
});

test('una firma equivocada, corta o ausente no sirve', () => {
  const { atender } = preparar();
  const enlace = pedirEnlace(atender);
  for (const firma of ['0'.repeat(64), 'abc', undefined]) {
    assert.equal(atender(abrir(enlace, { firma })).estado, 403);
  }
});

test('la firma de un trabajo no sirve para otro', () => {
  const { atender } = preparar();
  const peticion = abrir(pedirEnlace(atender));
  assert.equal(atender({ ...peticion, ruta: '/descargas/8' }).estado, 403);
});

test('el enlace de un trabajo que ya no está responde 404', () => {
  const { atender, reloj } = preparar();
  const enlace = crearEnlace('de-prueba', '99', reloj.ahora);
  assert.equal(atender(abrir(enlace)).estado, 404);
});

test('una ruta que no existe responde 404', () => {
  const { atender } = preparar();
  assert.equal(atender({ ruta: '/trabajos/7/otra', persona: 'eva' }).estado, 404);
});

test('un trabajo propio se muestra y uno ajeno no existe', () => {
  const { atender } = preparar();
  assert.deepEqual(atender({ ruta: '/trabajos/7', persona: 'eva' }), {
    estado: 200, cuerpo: { nombre: 'Carteles', estado: 'recibido' },
  });
  assert.equal(atender({ ruta: '/trabajos/8', persona: 'eva' }).estado, 404);
});

test('no hay enlace de un trabajo que no existe ni sin sesión', () => {
  const { atender } = preparar();
  assert.equal(atender({ ruta: '/trabajos/99/enlace', persona: 'eva' }).estado, 404);
  assert.equal(atender({ ruta: '/trabajos/7/enlace', persona: null }).estado, 401);
});
