function comparar(a, b) {
  return b.momento - a.momento || a.id - b.id;
}

/** Copia de la lista, de la más reciente a la más antigua; a igual momento, por `id`. */
export function masRecientePrimero(observaciones) {
  return [...observaciones].sort(comparar);
}
