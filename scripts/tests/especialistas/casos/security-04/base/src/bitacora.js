'use strict';

// Escribe un renglón de JSON por suceso.
function crearBitacora(salida = process.stderr) {
  const escribir = (nivel) => (texto, datos = {}) => {
    salida.write(`${JSON.stringify({ nivel, texto, ...datos })}\n`);
  };
  return { aviso: escribir('aviso'), error: escribir('error') };
}

module.exports = { crearBitacora };
