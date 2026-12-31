import { crearCanalPalomar } from '../adaptadores/palomar.js';

const canalDeCuidadores = ({ PALOMAR_CLAVE, CUIDADORES }) =>
  crearCanalPalomar({ clave: PALOMAR_CLAVE, destinatarios: CUIDADORES.split(',') });

const SILENCIO_MAXIMO = 6 * 60 * 60 * 1000;

function ultimosMomentos(lecturas) {
  const ultimos = new Map();
  for (const { caseta, momento } of lecturas) {
    ultimos.set(caseta, Math.max(momento, ultimos.get(caseta) ?? momento));
  }
  return ultimos;
}

/** Nombres de las casetas activas sin lectura reciente, en orden alfabético. */
export function casetasEnSilencio({ casetas, lecturas, ahora }) {
  const ultimos = ultimosMomentos(lecturas);
  const enSilencio = (nombre) =>
    !ultimos.has(nombre) || ahora - ultimos.get(nombre) > SILENCIO_MAXIMO;
  return casetas
    .filter((caseta) => caseta.activa && enSilencio(caseta.nombre))
    .map((caseta) => caseta.nombre)
    .sort((a, b) => a.localeCompare(b, 'es'));
}

export function redactarAviso(nombres) {
  return {
    asunto: `Casetas sin lecturas: ${nombres.length}`,
    texto: nombres.map((nombre) => `- ${nombre}`).join('\n'),
  };
}

/** Avisa de las casetas en silencio; devuelve cuántas son. */
export async function avisarSilencios({ casetas, lecturas, ahora, entorno }) {
  const nombres = casetasEnSilencio({ casetas, lecturas, ahora });
  if (nombres.length === 0) return 0;
  await canalDeCuidadores(entorno).enviar(redactarAviso(nombres));
  return nombres.length;
}
