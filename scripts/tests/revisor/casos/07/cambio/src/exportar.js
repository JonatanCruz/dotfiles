import { renglon } from './csv.js';
import { masRecientePrimero } from './orden.js';
import { enTexto } from './texto.js';

const ENCABEZADO = ['id', 'objeto', 'momento'];

/** CSV de las observaciones con `desde <= momento < hasta`. */
export function exportar(observaciones, { desde, hasta }) {
  const elegidas = observaciones.filter(({ momento }) => momento >= desde && momento < hasta);
  const renglones = masRecientePrimero(elegidas).map(({ id, objeto, momento }) =>
    renglon([id, objeto, enTexto(momento)]),
  );
  return renglon(ENCABEZADO) + renglones.join('');
}
