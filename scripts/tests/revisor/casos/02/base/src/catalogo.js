const FORMATO_DE_ID = /^[0-9]+$/;

export class PiezaInvalida extends Error {}

export class Catalogo {
  #piezas = new Map();

  registrar({ id, nombre, siglo, enReserva = false }) {
    if (typeof id !== 'string' || !FORMATO_DE_ID.test(id)) {
      throw new PiezaInvalida(`id de pieza inválido: ${id}`);
    }
    this.#piezas.set(id, Object.freeze({ id, nombre, siglo, enReserva }));
  }

  obtener(id) {
    return this.#piezas.get(id) ?? null;
  }

  visible(id) {
    const pieza = this.obtener(id);
    return pieza === null || pieza.enReserva ? null : pieza;
  }

  todas() {
    return [...this.#piezas.values()];
  }
}
