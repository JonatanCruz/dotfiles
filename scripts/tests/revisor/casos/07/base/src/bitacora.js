export class Bitacora {
  #observaciones = [];

  registrar(observacion) {
    this.#observaciones.push(Object.freeze({ ...observacion }));
  }

  todas() {
    return [...this.#observaciones];
  }
}
