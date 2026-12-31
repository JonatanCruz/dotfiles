const escribir = (temperatura) => `${temperatura.toFixed(1)} °C`;

function agruparPorCaseta(lecturas) {
  const grupos = new Map();
  for (const { caseta, temperatura } of lecturas) {
    if (!grupos.has(caseta)) grupos.set(caseta, []);
    grupos.get(caseta).push(temperatura);
  }
  return grupos;
}

function medir(temperaturas) {
  let minima = temperaturas[0];
  let maxima = temperaturas[0];
  let suma = 0;
  for (const valor of temperaturas) {
    if (valor < minima) minima = valor;
    if (valor > maxima) maxima = valor;
    suma += valor;
  }
  return { minima, maxima, promedio: suma / temperaturas.length };
}

/** Mínima, máxima y promedio de cada caseta con lecturas, en orden alfabético. */
export function resumirCasetas(lecturas) {
  return [...agruparPorCaseta(lecturas)]
    .map(([caseta, temperaturas]) => ({ caseta, ...medir(temperaturas) }))
    .sort((a, b) => a.caseta.localeCompare(b.caseta, 'es'));
}

/** Un renglón por caseta. */
export function redactarResumen(lecturas) {
  return resumirCasetas(lecturas)
    .map(
      ({ caseta, minima, maxima, promedio }) =>
        `${caseta}: mín ${escribir(minima)}, máx ${escribir(maxima)}, ` +
        `promedio ${escribir(promedio)}`,
    )
    .join('\n');
}
