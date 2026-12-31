export const POR_PAGINA = 20;

export class PaginaInvalida extends RangeError {}

function masRecientePrimero(a, b) {
  return b.momento - a.momento || a.id - b.id;
}

/** Página `numero` (desde 1) de las observaciones, de la más reciente a la más antigua. */
export function paginar(observaciones, numero) {
  const paginas = Math.max(1, Math.ceil(observaciones.length / POR_PAGINA));
  if (!Number.isInteger(numero) || numero < 1 || numero > paginas) {
    throw new PaginaInvalida(`la página debe ser un entero de 1 a ${paginas}`);
  }
  const inicio = (numero - 1) * POR_PAGINA;
  return {
    pagina: numero,
    paginas,
    observaciones: [...observaciones]
      .sort(masRecientePrimero)
      .slice(inicio, inicio + POR_PAGINA),
  };
}
