/** Renglones del inventario de la oficina. */
export function inventario(catalogo) {
  return catalogo
    .todas()
    .map(({ id, nombre, enReserva }) => `${id} ${nombre}${enReserva ? ' (en reserva)' : ''}`);
}
