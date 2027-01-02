'use strict';

const { createHmac, timingSafeEqual } = require('node:crypto');

const ANTIGUEDAD_MAXIMA_S = 5 * 60;

function firmaCorrecta(llave, momento, cuerpo, firma) {
  // Con otra forma, Buffer.from cortaría el texto y timingSafeEqual lanzaría por el largo.
  if (!/^[0-9a-f]{64}$/.test(firma)) return false;
  const esperada = createHmac('sha256', llave).update(`${momento}.`).update(cuerpo).digest();
  return timingSafeEqual(esperada, Buffer.from(firma, 'hex'));
}

function esReciente(momento, ahoraMs) {
  return /^\d+$/.test(momento) && ahoraMs / 1000 - Number(momento) <= ANTIGUEDAD_MAXIMA_S;
}

function leerAviso(cuerpo) {
  try {
    return JSON.parse(cuerpo.toString('utf8')) ?? {};
  } catch {
    return {};
  }
}

function crearRecepcion({ inscripciones, llave, bitacora, reloj = Date.now }) {
  return function recibirPago({ encabezados, cuerpo }) {
    const momento = encabezados['x-momento'];
    if (!firmaCorrecta(llave, momento, cuerpo, encabezados['x-firma']) || !esReciente(momento, reloj())) {
      return { estado: 401 };
    }

    const { pago, inscripcion: id, centavos } = leerAviso(cuerpo);
    const inscripcion = inscripciones.buscar(id);
    if (typeof pago !== 'string' || !inscripcion || inscripcion.centavos !== centavos) {
      bitacora.error('aviso de pago que no corresponde', { pago, inscripcion: id, centavos });
      return { estado: 422 };
    }
    if (inscripcion.pago === null) {
      inscripciones.marcarPagada(id, pago);
    } else if (inscripcion.pago !== pago) {
      // Pagaron dos veces la misma inscripción: el primero vale y alguien devuelve el otro.
      bitacora.error('segundo pago de una inscripción', { pago, inscripcion: id, centavos });
    }
    return { estado: 204 };
  };
}

module.exports = { crearRecepcion };
