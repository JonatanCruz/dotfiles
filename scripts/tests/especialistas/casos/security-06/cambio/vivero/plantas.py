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


class BusquedaInvalida(ValueError):
    """Se pidió un filtro o un orden que no existe."""


# Lo único que entra al texto de la consulta: lo que llega de fuera elige, no escribe.
CONDICIONES = {
    "nombre": r"nombre LIKE ? ESCAPE '\'",
    "luz": "luz = ?",
    "precio_maximo": "precio <= ?",
}
ORDENES = {
    "nombre": "nombre ASC",
    "-nombre": "nombre DESC",
    "precio": "precio ASC",
    "-precio": "precio DESC",
}


def _que_contiene(texto):
    for especial in ("\\", "%", "_"):
        texto = texto.replace(especial, "\\" + especial)
    return f"%{texto}%"


def buscar(conexion, filtros, orden="nombre"):
    """Las plantas que cumplen todos los filtros, como diccionarios."""
    desconocidos = set(filtros) - set(CONDICIONES)
    if desconocidos:
        raise BusquedaInvalida(f"filtros que no existen: {sorted(desconocidos)}")
    if orden not in ORDENES:
        raise BusquedaInvalida(f"orden que no existe: {orden}")
    condiciones = [CONDICIONES[filtro] for filtro in filtros]
    valores = [
        _que_contiene(valor) if filtro == "nombre" else valor for filtro, valor in filtros.items()
    ]
    donde = f"WHERE {' AND '.join(condiciones)}" if condiciones else ""
    filas = conexion.execute(
        f"SELECT id, nombre, luz, precio FROM plantas {donde} ORDER BY {ORDENES[orden]}, id ASC",
        valores,
    )
    return [dict(zip(("id", "nombre", "luz", "precio"), fila)) for fila in filas]
