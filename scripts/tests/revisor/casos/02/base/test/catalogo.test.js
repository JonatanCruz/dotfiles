import assert from 'node:assert/strict';
import { test } from 'node:test';

import { Catalogo, PiezaInvalida } from '../src/catalogo.js';
import { fichaPublica } from '../src/ficha.js';
import { inventario } from '../src/inventario.js';
import { fallaCon } from './apoyo/errores.js';

function catalogo() {
  const piezas = new Catalogo();
  piezas.registrar({ id: '12', nombre: 'Reloj de mesa', siglo: 'XVIII' });
  piezas.registrar({ id: '13', nombre: 'Clepsidra', siglo: 'II', enReserva: true });
  return piezas;
}

test('rechaza un id que no es numérico', async () => {
  const registrar = () => new Catalogo().registrar({ id: '../12', nombre: 'x', siglo: 'I' });
  assert.equal(await fallaCon(registrar, PiezaInvalida), true);
});

test('la ficha pública describe la pieza', () => {
  assert.deepEqual(fichaPublica(catalogo(), '12'), {
    titulo: 'Reloj de mesa',
    detalle: 'Siglo XVIII',
  });
  assert.equal(fichaPublica(catalogo(), '13'), null);
});

test('el inventario trae todas las piezas', () => {
  assert.deepEqual(inventario(catalogo()), ['12 Reloj de mesa', '13 Clepsidra (en reserva)']);
});
