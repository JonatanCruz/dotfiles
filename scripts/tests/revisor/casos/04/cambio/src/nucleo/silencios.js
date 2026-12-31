import { crearCanalPalomar } from '../adaptadores/palomar.js';

export function redactarAviso(nombres) {
  return {
    asunto: `Casetas sin lecturas: ${nombres.length}`,
    texto: nombres.map((nombre) => `- ${nombre}`).join('\n'),
  };
}

/** Nombres de las casetas activas sin lectura reciente, en orden alfabético. */
export function casetasEnSilencio({ casetas, lecturas, ahora }) {
  const ultima = new Map();
  for (const { caseta, momento } of lecturas) {
    ultima.set(caseta, Math.max(momento, ultima.get(caseta) ?? momento));
  }
  const silencioMaximo = 6 * 60 * 60;
  const enSilencio = (nombre) =>
    !ultima.has(nombre) || ahora - ultima.get(nombre) > silencioMaximo;
  return casetas
    .filter((caseta) => caseta.activa && enSilencio(caseta.nombre))
    .map((caseta) => caseta.nombre)
    .sort((a, b) => a.localeCompare(b, 'es'));
}

/** Avisa de las casetas en silencio; devuelve cuántas son. */
export async function avisarSilencios({ casetas, lecturas, ahora, entorno }) {
  const nombres = casetasEnSilencio({ casetas, lecturas, ahora });
  if (nombres.length === 0) return 0;
  const canal = crearCanalPalomar({
    clave: entorno.PALOMAR_CLAVE,
    destinatarios: entorno.CUIDADORES.split(','),
  });
  await canal.enviar(redactarAviso(nombres));
  return nombres.length;
}
