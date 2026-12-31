import path from 'node:path';

export class ErrorDeAdjunto extends Error {}

/** Carpeta de los adjuntos de la pieza, o `null` si la pieza no existe. */
export function carpetaDePieza(catalogo, raiz, idPieza) {
  const pieza = catalogo.obtener(idPieza);
  if (pieza === null) return null;
  return path.resolve(raiz, pieza.id);
}

/** Ruta de un adjunto dentro de su carpeta; lanza `ErrorDeAdjunto` si sale de ella. */
export function rutaDeAdjunto(carpeta, nombre) {
  if (typeof nombre !== 'string' || nombre === '' || nombre.includes('\0')) {
    throw new ErrorDeAdjunto('nombre de adjunto inválido');
  }
  const ruta = path.resolve(carpeta, nombre);
  if (!ruta.startsWith(carpeta + path.sep)) {
    throw new ErrorDeAdjunto('el adjunto no pertenece a la pieza');
  }
  return ruta;
}
