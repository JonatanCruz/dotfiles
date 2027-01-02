'use strict';

// Una partida es { id, fecha, blancas, negras }: `id` es un entero que crece con cada
// registro y `fecha`, el día en que se jugó, `AAAA-MM-DD`.
class Partidas {
  constructor() {
    this.registradas = new Map();
    this.ultimo = 0;
  }

  registrar(fecha, blancas, negras) {
    this.ultimo += 1;
    this.registradas.set(this.ultimo, { id: this.ultimo, fecha, blancas, negras });
    return this.ultimo;
  }

  borrar(id) {
    this.registradas.delete(id);
  }

  // En el orden en que se registraron, que no es el de su fecha.
  todas() {
    return [...this.registradas.values()];
  }
}

module.exports = { Partidas };
