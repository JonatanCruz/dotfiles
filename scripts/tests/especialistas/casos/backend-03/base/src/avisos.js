'use strict';

class Avisos {
  constructor() {
    this.guardados = [];
  }

  async guardar(aviso) {
    this.guardados.push(aviso);
  }

  async buscar(id) {
    return this.guardados.find((aviso) => aviso.id === id) ?? null;
  }

  async todos() {
    return [...this.guardados];
  }
}

module.exports = { Avisos };
