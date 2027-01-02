import sqlite3

ESQUEMA = """
CREATE TABLE IF NOT EXISTS lotes (
    id INTEGER PRIMARY KEY,
    nombre TEXT NOT NULL,
    existencia INTEGER NOT NULL CHECK (existencia >= 0)
);
CREATE TABLE IF NOT EXISTS apartados (
    folio TEXT PRIMARY KEY,
    cliente TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS renglones (
    id INTEGER PRIMARY KEY,
    folio TEXT NOT NULL REFERENCES apartados (folio),
    lote INTEGER NOT NULL REFERENCES lotes (id),
    cantidad INTEGER NOT NULL
);
"""


def abrir(ruta):
    conexion = sqlite3.connect(ruta, timeout=5)
    conexion.execute("PRAGMA foreign_keys = ON")
    conexion.executescript(ESQUEMA)
    return conexion
