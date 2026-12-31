/** Ficha que ve el visitante, o `null`. */
export function fichaPublica(catalogo, id) {
  const pieza = catalogo.visible(id);
  if (pieza === null) return null;
  return { titulo: pieza.nombre, detalle: `Siglo ${pieza.siglo}` };
}
