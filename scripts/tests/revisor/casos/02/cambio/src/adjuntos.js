import { lstat, readFile, readdir } from 'node:fs/promises';
import path from 'node:path';

import { ErrorDeAdjunto, carpetaDePieza, rutaDeAdjunto } from './carpetas.js';

export const TAMANO_MAXIMO = 5 * 1024 * 1024;

const TIPOS = new Map([
  ['.jpg', 'imagen'],
  ['.png', 'imagen'],
  ['.pdf', 'documento'],
  ['.txt', 'documento'],
]);

const NO_EXISTE = new Set(['ENOENT', 'ENOTDIR', 'ENAMETOOLONG']);

async function siExiste(promesa, siNo) {
  try {
    return await promesa;
  } catch (error) {
    if (NO_EXISTE.has(error.code)) return siNo;
    throw error;
  }
}

/** Contenido del adjunto, o `null` si no existe. */
export async function leerAdjunto(catalogo, raiz, idPieza, nombre) {
  const carpeta = carpetaDePieza(catalogo, raiz, idPieza);
  if (carpeta === null) return null;
  const ruta = rutaDeAdjunto(carpeta, nombre);
  const datos = await siExiste(lstat(ruta), null);
  if (datos === null) return null;
  if (!datos.isFile()) {
    throw new ErrorDeAdjunto('el adjunto no es un archivo');
  }
  if (datos.size > TAMANO_MAXIMO) {
    throw new ErrorDeAdjunto('el adjunto supera el tamaño máximo');
  }
  return readFile(ruta);
}

export function tipoDeAdjunto(nombre) {
  return TIPOS.get(path.extname(nombre).toLowerCase()) ?? 'otro';
}

/** Nombre, tamaño y tipo de cada adjunto, por nombre; `null` si la pieza no existe. */
export async function listarAdjuntos(catalogo, raiz, idPieza) {
  const carpeta = carpetaDePieza(catalogo, raiz, idPieza);
  if (carpeta === null) return null;
  const entradas = await siExiste(readdir(carpeta, { withFileTypes: true }), []);
  const nombres = entradas
    .filter((entrada) => entrada.isFile())
    .map((entrada) => entrada.name)
    .sort((a, b) => a.localeCompare(b, 'es'));
  return Promise.all(
    nombres.map(async (nombre) => {
      const { size } = await lstat(path.join(carpeta, nombre));
      return { nombre, bytes: size, tipo: tipoDeAdjunto(nombre) };
    }),
  );
}
