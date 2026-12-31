import { renglon } from './csv.js';

/** CSV de los objetos que se han observado, sin repetir y por nombre. */
export function csvDeObjetos(observaciones) {
  const objetos = [...new Set(observaciones.map(({ objeto }) => objeto))];
  objetos.sort((a, b) => a.localeCompare(b, 'es'));
  return renglon(['objeto']) + objetos.map((objeto) => renglon([objeto])).join('');
}
