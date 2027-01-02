'use strict';

const { crearEnlace, enlaceValido } = require('./enlaces');

const NO_EXISTE = { estado: 404, cuerpo: { error: 'no existe' } };
const SIN_SESION = { estado: 401, cuerpo: { error: 'falta la sesión' } };
const ENLACE_INVALIDO = { estado: 403, cuerpo: { error: 'el enlace no sirve' } };

function crearServidor({ trabajos, archivos, secreto, reloj = Date.now }) {
  function listar(persona) {
    const propios = trabajos.deDueno(persona);
    return { estado: 200, cuerpo: propios.map(({ id, nombre }) => ({ id, nombre })) };
  }

  function mostrar(id, persona) {
    const trabajo = trabajos.buscar(id);
    if (!trabajo || trabajo.dueno !== persona) return NO_EXISTE;
    return { estado: 200, cuerpo: { nombre: trabajo.nombre, estado: trabajo.estado } };
  }

  function enlazar(id) {
    const trabajo = trabajos.buscar(id);
    if (!trabajo) return NO_EXISTE;
    return { estado: 200, cuerpo: { enlace: crearEnlace(secreto, id, reloj()) } };
  }

  function descargar(id, parametros) {
    if (!enlaceValido(secreto, id, parametros, reloj())) return ENLACE_INVALIDO;
    const trabajo = trabajos.buscar(id);
    if (!trabajo) return NO_EXISTE;
    return { estado: 200, cuerpo: archivos.leer(trabajo.archivo) };
  }

  return function atender({ ruta, parametros = {}, persona }) {
    const descarga = /^\/descargas\/(\w+)$/.exec(ruta);
    if (descarga) return descargar(descarga[1], parametros);

    const trabajo = /^\/trabajos(?:\/(\w+)(\/enlace)?)?$/.exec(ruta);
    if (!trabajo) return NO_EXISTE;
    if (!persona) return SIN_SESION;
    const [, id, enlace] = trabajo;
    if (!id) return listar(persona);
    return enlace ? enlazar(id, persona) : mostrar(id, persona);
  };
}

module.exports = { crearServidor };
