'use strict';

class Precios {
  constructor() {
    this.porProducto = new Map();
  }

  guardar(lista) {
    for (const { producto, centavos } of lista) this.porProducto.set(producto, centavos);
  }

  de(producto) {
    return this.porProducto.get(producto) ?? null;
  }
}

module.exports = { Precios };
