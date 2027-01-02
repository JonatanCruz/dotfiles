import sqlite3

# `apartados.lote` y `bitacora.lote` no son llaves foráneas: siguen ahí después de la baja.
ESQUEMA = """
CREATE TABLE lotes (id INTEGER PRIMARY KEY, nombre TEXT NOT NULL);
CREATE TABLE etiquetas (lote INTEGER NOT NULL REFERENCES lotes (id), texto TEXT NOT NULL);
CREATE TABLE apartados (
    id INTEGER PRIMARY KEY,
    lote INTEGER NOT NULL,
    estado TEXT NOT NULL CHECK (estado IN ('pendiente', 'entregado'))
);
CREATE TABLE bitacora (id INTEGER PRIMARY KEY, lote INTEGER NOT NULL, quien TEXT NOT NULL);
"""


def abrir(ruta=":memory:"):
    conexion = sqlite3.connect(ruta)
    conexion.executescript(ESQUEMA)
    return conexion
