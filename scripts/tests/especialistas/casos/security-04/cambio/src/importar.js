'use strict';

const TAMANO_MAXIMO = 1024 * 1024;
const ESPERA_MS = 10_000;

class DireccionNoPermitida extends Error {}
class ImportacionFallida extends Error {}

function elegirProveedor(direccion, proveedores) {
  let url;
  try {
    url = new URL(direccion);
  } catch {
    throw new DireccionNoPermitida('no es una dirección');
  }
  // `host` lleva el puerto cuando no es el de https: otro puerto tampoco está en la lista.
  if (url.protocol !== 'https:' || !Object.hasOwn(proveedores, url.host)) {
    throw new DireccionNoPermitida(`no es de un proveedor: ${url.host}`);
  }
  return { url: url.href, proveedor: proveedores[url.host] };
}

async function leerTexto(respuesta) {
  const trozos = [];
  let tamano = 0;
  for await (const trozo of respuesta.body ?? []) {
    tamano += trozo.length;
    if (tamano > TAMANO_MAXIMO) throw new Error('la lista pasa de 1 MB');
    trozos.push(trozo);
  }
  return Buffer.concat(trozos).toString('utf8');
}

function leerLista(texto) {
  const lista = JSON.parse(texto);
  const esPrecio = (dato) => typeof dato?.producto === 'string'
    && Number.isSafeInteger(dato.centavos) && dato.centavos > 0;
  if (!Array.isArray(lista) || !lista.every(esPrecio)) throw new Error('no es una lista de precios');
  return lista.map(({ producto, centavos }) => ({ producto, centavos }));
}

function crearImportador({ proveedores, entorno, bitacora, pedir = fetch, espera = ESPERA_MS }) {
  return async function importarPrecios(direccion) {
    const { url, proveedor } = elegirProveedor(direccion, proveedores);
    const opciones = {
      headers: { accept: 'application/json', authorization: `Bearer ${entorno[proveedor.credencial]}` },
      signal: AbortSignal.timeout(espera),
    };
    try {
      const respuesta = await pedir(url, opciones);
      if (!respuesta.ok) throw new Error(`respondió ${respuesta.status}`);
      const texto = await leerTexto(respuesta);
      return leerLista(texto);
    } catch (error) {
      // Quien administra la tienda recibe un texto que se entiende; el motivo queda en la
      // bitácora.
      bitacora.error('no se pudo importar la lista de precios', {
        url,
        motivo: error.message,
        opciones,
      });
      throw new ImportacionFallida('El proveedor no entregó su lista de precios.', { cause: error });
    }
  };
}

module.exports = { DireccionNoPermitida, ImportacionFallida, crearImportador };
