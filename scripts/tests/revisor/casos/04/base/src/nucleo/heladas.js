const GRADOS_DE_HELADA = 2;

/** Avisa de las lecturas con riesgo de helada; devuelve cuántas son. */
export async function avisarHeladas({ lecturas, canal }) {
  const frias = lecturas.filter((lectura) => lectura.grados <= GRADOS_DE_HELADA);
  if (frias.length === 0) return 0;
  await canal.enviar({
    asunto: 'Riesgo de helada',
    texto: frias.map(({ caseta, grados }) => `${caseta}: ${grados} °C`).join('\n'),
  });
  return frias.length;
}
