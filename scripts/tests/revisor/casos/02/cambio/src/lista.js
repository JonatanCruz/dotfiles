import { readdir, stat } from 'node:fs/promises';
import path from 'node:path';

import { validarId } from './piezas.js';

const KIB = 1024;
const MIB = 1024 * KIB;

/** `512 B`, `1.5 KiB`, `4.0 MiB`. */
export function tamanoLegible(bytes) {
  if (bytes < KIB) return `${bytes} B`;
  if (bytes < MIB) return `${(bytes / KIB).toFixed(1)} KiB`;
  return `${(bytes / MIB).toFixed(1)} MiB`;
}

async function leerCarpeta(carpeta) {
  try {
    return await readdir(carpeta, { withFileTypes: true });
  } catch (error) {
    if (error.code === 'ENOENT') return [];
    throw error;
  }
}

/** Nombre y tamaño de cada adjunto de la pieza, por nombre. */
export async function listarAdjuntos(raiz, idPieza) {
  const carpeta = path.join(raiz, validarId(idPieza));
  const entradas = await leerCarpeta(carpeta);
  const nombres = entradas
    .filter((entrada) => entrada.isFile())
    .map((entrada) => entrada.name)
    .sort((a, b) => a.localeCompare(b, 'es'));

  return Promise.all(
    nombres.map(async (nombre) => {
      const { size } = await stat(path.join(carpeta, nombre));
      return { nombre, tamano: tamanoLegible(size) };
    }),
  );
}
