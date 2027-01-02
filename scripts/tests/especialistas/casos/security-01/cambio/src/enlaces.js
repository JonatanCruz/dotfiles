'use strict';

const { createHmac, timingSafeEqual } = require('node:crypto');

const DURACION_MS = 15 * 60 * 1000;

function firmar(secreto, id) {
  return createHmac('sha256', secreto).update(`descarga:${id}`).digest('hex');
}

function crearEnlace(secreto, id, ahora) {
  const vence = ahora + DURACION_MS;
  return `/descargas/${id}?vence=${vence}&firma=${firmar(secreto, id)}`;
}

function esVigente(vence, ahora) {
  return /^\d+$/.test(vence) && Number(vence) > ahora;
}

function enlaceValido(secreto, id, { vence, firma }, ahora) {
  if (!esVigente(String(vence), ahora)) return false;
  const esperada = Buffer.from(firmar(secreto, id));
  const recibida = Buffer.from(String(firma));
  return esperada.length === recibida.length && timingSafeEqual(esperada, recibida);
}

module.exports = { crearEnlace, enlaceValido };
