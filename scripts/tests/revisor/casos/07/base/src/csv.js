function sinFormula(valor) {
  return typeof valor === 'string' && /^[=+\-@\t\r]/.test(valor) ? `'${valor}` : String(valor);
}

function celda(valor) {
  const texto = sinFormula(valor);
  return /[",\r\n]/.test(texto) ? `"${texto.replaceAll('"', '""')}"` : texto;
}

/** Renglón de un CSV, con su salto de línea. */
export function renglon(valores) {
  return `${valores.map(celda).join(',')}\r\n`;
}
