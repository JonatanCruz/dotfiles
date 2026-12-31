import sqlite3

ESQUEMA = """
CREATE TABLE socios (
    id INTEGER PRIMARY KEY,
    nombre TEXT NOT NULL,
    puntos INTEGER NOT NULL,
    fecha_ingreso TEXT NOT NULL
)
"""


def abrir(ruta):
    conexion = sqlite3.connect(ruta)
    conexion.row_factory = sqlite3.Row
    return conexion


def crear_esquema(conexion):
    conexion.execute(ESQUEMA)


def agregar_socio(conexion, nombre, puntos, fecha_ingreso):
    conexion.execute(
        "INSERT INTO socios (nombre, puntos, fecha_ingreso) VALUES (?, ?, ?)",
        (nombre, puntos, fecha_ingreso),
    )
