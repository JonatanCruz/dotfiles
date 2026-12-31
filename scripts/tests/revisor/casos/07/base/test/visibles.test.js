import assert from 'node:assert/strict';
import { test } from 'node:test';

import { enTexto } from '../src/texto.js';
import { csvDeObjetos } from '../src/visibles.js';

test('lista los objetos sin repetir', () => {
  const observaciones = ['Venus', 'Luna', 'Venus', 'M31, "Andrómeda"'].map((objeto) => ({ objeto }));
  assert.equal(csvDeObjetos(observaciones), 'objeto\r\nLuna\r\n"M31, ""Andrómeda"""\r\nVenus\r\n');
});

test('un texto que parece fórmula se escribe como texto', () => {
  assert.equal(csvDeObjetos([{ objeto: '=HYPERLINK(1)' }]), "objeto\r\n'=HYPERLINK(1)\r\n");
});

test('escribe el momento en UTC', () => {
  assert.equal(enTexto(Date.UTC(2030, 0, 15, 12)), '2030-01-15 12:00');
});
