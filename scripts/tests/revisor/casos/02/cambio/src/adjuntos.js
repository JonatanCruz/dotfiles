import { readFile, stat } from 'node:fs/promises';
import path from 'node:path';

import { validarId } from './piezas.js';

export const TAMANO_MAXIMO = 5 * 1024 * 1024;

export class ErrorDeAdjunto extends Error {}

function resolverRuta(raiz, idPieza, nombre) {
  if (typeof nombre !== 'string' || nombre === '' || nombre.includes('\0')) {
    throw new ErrorDeAdjunto('nombre de adjunto inválido');
  }
  const carpeta = path.resolve(raiz, validarId(idPieza));
  const ruta = path.resolve(carpeta, nombre);
  if (!ruta.startsWith(carpeta)) {
    throw new ErrorDeAdjunto('el adjunto no pertenece a la pieza');
  }
  return ruta;
}

async function medir(ruta) {
  try {
    return await stat(ruta);
  } catch (error) {
    if (error.code === 'ENOENT' || error.code === 'ENOTDIR') return null;
    throw error;
  }
}

/** Contenido del adjunto, o `null` si no existe. */
export async function leerAdjunto(raiz, idPieza, nombre) {
  const ruta = resolverRuta(raiz, idPieza, nombre);
  const datos = await medir(ruta);
  if (datos === null) return null;
  if (!datos.isFile()) {
    throw new ErrorDeAdjunto('el adjunto no es un archivo');
  }
  if (datos.size > TAMANO_MAXIMO) {
    throw new ErrorDeAdjunto('el adjunto supera el tamaño máximo');
  }
  return readFile(ruta);
}
