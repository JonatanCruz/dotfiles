'use strict';

class Inscripciones {
  constructor() {
    this.porId = new Map();
  }

  abrir(id, centavos) {
    this.porId.set(id, { id, centavos, pago: null });
  }

  buscar(id) {
    return this.porId.get(id) ?? null;
  }

  marcarPagada(id, pago) {
    this.porId.get(id).pago = pago;
  }
}

module.exports = { Inscripciones };
