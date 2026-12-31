const FORMATO_DE_ID = /^[0-9]+$/;

export class PiezaInvalida extends Error {}

export function validarId(id) {
  if (typeof id !== 'string' || !FORMATO_DE_ID.test(id)) {
    throw new PiezaInvalida(`id de pieza inválido: ${id}`);
  }
  return id;
}
