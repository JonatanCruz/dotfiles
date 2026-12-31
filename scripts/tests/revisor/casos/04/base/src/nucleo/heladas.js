import { enGrados } from '../unidades.js';

const HELADA = 20;

/** Avisa de las lecturas con riesgo de helada; devuelve cuántas son. */
export async function avisarHeladas({ lecturas, canal }) {
  const frias = lecturas.filter((lectura) => lectura.temperatura <= HELADA);
  if (frias.length === 0) return 0;
  await canal.enviar({
    asunto: 'Riesgo de helada',
    texto: frias.map((fria) => `${fria.caseta}: ${enGrados(fria.temperatura)}`).join('\n'),
  });
  return frias.length;
}
