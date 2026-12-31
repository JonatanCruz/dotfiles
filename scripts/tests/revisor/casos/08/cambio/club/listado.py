import logging

registro = logging.getLogger(__name__)

COLUMNAS = {"puntos": "puntos", "ingreso": "fecha_ingreso"}
SENTIDOS = {"ascendente": "ASC", "descendente": "DESC"}


class OrdenInvalido(ValueError):
    pass


def _clausula_de_orden(campo, sentido):
    if campo not in COLUMNAS:
        raise OrdenInvalido(f"campo de orden inválido: {campo!r}")
    if sentido not in SENTIDOS:
        raise OrdenInvalido(f"sentido de orden inválido: {sentido!r}")
    return f"{COLUMNAS[campo]} {SENTIDOS[sentido]}, id ASC"


def listar_socios(conexion, anotar_consulta, campo="ingreso", sentido="ascendente"):
    """Socios en el orden pedido. `anotar_consulta(campo, sentido)` escribe la bitácora."""
    orden = _clausula_de_orden(campo, sentido)
    filas = conexion.execute(
        f"SELECT id, nombre, puntos, fecha_ingreso FROM socios ORDER BY {orden}"
    ).fetchall()
    try:
        anotar_consulta(campo, sentido)
    except Exception:
        registro.exception("No se pudo anotar la consulta de socios")
    return [dict(fila) for fila in filas]
