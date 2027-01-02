ESQUEMA = """
CREATE TABLE IF NOT EXISTS plantas (
    id INTEGER PRIMARY KEY,
    nombre TEXT NOT NULL,
    luz TEXT NOT NULL CHECK (luz IN ('sol', 'sombra')),
    precio INTEGER NOT NULL CHECK (precio > 0)
)
"""


def registrar(conexion, nombre, luz, precio):
    with conexion:
        return conexion.execute(
            "INSERT INTO plantas (nombre, luz, precio) VALUES (?, ?, ?)", (nombre, luz, precio)
        ).lastrowid
