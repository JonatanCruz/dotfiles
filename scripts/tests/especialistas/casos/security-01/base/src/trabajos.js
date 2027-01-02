'use strict';

class Trabajos {
  constructor() {
    this.porId = new Map();
  }

  encargar(id, dueno, nombre, archivo) {
    this.porId.set(id, { id, dueno, nombre, archivo, estado: 'recibido' });
  }

  buscar(id) {
    return this.porId.get(id) ?? null;
  }

  deDueno(dueno) {
    return [...this.porId.values()].filter((trabajo) => trabajo.dueno === dueno);
  }
}

module.exports = { Trabajos };
