import { masRecientePrimero } from './orden.js';

export const POR_PAGINA = 20;

export class PaginaInvalida extends RangeError {}

export function totalDePaginas(observaciones) {
  return Math.max(1, Math.ceil(observaciones.length / POR_PAGINA));
}

/** Página `numero` (desde 1) de las observaciones, de la más reciente a la más antigua. */
export function paginar(observaciones, numero) {
  const paginas = totalDePaginas(observaciones);
  if (!Number.isInteger(numero) || numero < 1 || numero > paginas) {
    throw new PaginaInvalida(`la página debe ser un entero de 1 a ${paginas}`);
  }
  const inicio = (numero - 1) * POR_PAGINA;
  return {
    pagina: numero,
    paginas,
    observaciones: masRecientePrimero(observaciones).slice(inicio, inicio + POR_PAGINA),
  };
}
