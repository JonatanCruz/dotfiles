/** `2030-01-15 12:00` en UTC, a partir de milisegundos. */
export function enTexto(momento) {
  return new Date(momento).toISOString().slice(0, 16).replace('T', ' ');
}
