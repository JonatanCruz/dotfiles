'use strict';

class ArchivoInvalido extends Error {
  constructor(linea, motivo) {
    super(`línea ${linea}: ${motivo}`);
    this.linea = linea;
  }
}

// Separa el texto en renglones: los campos de cada uno y la línea en la que empieza.
function separar(texto) {
  const renglones = [];
  let campos = [];
  let campo = '';
  let entreComillas = false;
  let linea = 1;
  let inicio = 1;

  function cerrarRenglon() {
    renglones.push({ campos: [...campos, campo], linea: inicio });
    campos = [];
    campo = '';
    inicio = linea;
  }

  for (let i = 0; i < texto.length; i += 1) {
    const letra = texto[i];
    if (letra === '\n') linea += 1;
    if (entreComillas && letra === '"' && texto[i + 1] === '"') {
      campo += '"';
      i += 1;
    } else if (letra === '"') {
      entreComillas = !entreComillas;
    } else if (letra === ';' && !entreComillas) {
      campos.push(campo);
      campo = '';
    } else if (letra === '\n' && !entreComillas) {
      cerrarRenglon();
    } else {
      campo += letra;
    }
  }
  if (campo !== '' || campos.length > 0) cerrarRenglon();
  return renglones;
}

function leerPiezas(texto) {
  return separar(texto).map(({ campos, linea }) => {
    if (campos.length !== 3) throw new ArchivoInvalido(linea, 'no tiene tres campos');
    const [nombre, ano, nota] = campos;
    if (!/^\d+$/.test(ano)) throw new ArchivoInvalido(linea, 'el año no es un número');
    return { nombre, ano: Number(ano), nota };
  });
}

module.exports = { ArchivoInvalido, leerPiezas };
