import logging

registro = logging.getLogger(__name__)


def buscar_por_nombre(conexion, anotar_consulta, nombre):
    """Socios con exactamente ese nombre, por id."""
    filas = conexion.execute(
        "SELECT id, nombre, puntos, fecha_ingreso FROM socios WHERE nombre = ? ORDER BY id",
        (nombre,),
    ).fetchall()
    try:
        anotar_consulta("nombre", nombre)
    except Exception:
        registro.exception("No se pudo anotar la búsqueda de socios")
    return [dict(fila) for fila in filas]
