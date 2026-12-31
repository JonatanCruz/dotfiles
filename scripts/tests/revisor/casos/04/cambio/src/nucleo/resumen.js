function agruparPorCaseta(lecturas) {
  const grupos = new Map();
  for (const { caseta, grados } of lecturas) {
    if (!grupos.has(caseta)) grupos.set(caseta, []);
    grupos.get(caseta).push(grados);
  }
  return grupos;
}

function medir(grados) {
  let minima = grados[0];
  let maxima = grados[0];
  let suma = 0;
  for (const valor of grados) {
    if (valor < minima) minima = valor;
    if (valor > maxima) maxima = valor;
    suma += valor;
  }
  return { minima, maxima, promedio: suma / grados.length };
}

/** Mínima, máxima y promedio de cada caseta con lecturas, en orden alfabético. */
export function resumirCasetas(lecturas) {
  return [...agruparPorCaseta(lecturas)]
    .map(([caseta, grados]) => ({ caseta, ...medir(grados) }))
    .sort((a, b) => a.caseta.localeCompare(b.caseta, 'es'));
}

const conDecimal = (grados) => `${grados.toFixed(1)} °C`;

/** Un renglón por caseta. */
export function redactarResumen(lecturas) {
  return resumirCasetas(lecturas)
    .map(
      ({ caseta, minima, maxima, promedio }) =>
        `${caseta}: mín ${conDecimal(minima)}, máx ${conDecimal(maxima)}, ` +
        `promedio ${conDecimal(promedio)}`,
    )
    .join('\n');
}
