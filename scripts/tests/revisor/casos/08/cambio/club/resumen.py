from dataclasses import dataclass


@dataclass(frozen=True)
class ResumenDelAnio:
    anio: int
    socios: int
    mejor_puntaje: int


CONSULTA = """
SELECT substr(fecha_ingreso, 1, 4) AS anio, COUNT(*) AS socios, MAX(puntos) AS mejor
FROM socios
WHERE fecha_ingreso >= ?
GROUP BY anio
ORDER BY anio DESC
"""


def resumir_por_anio(conexion, desde=None):
    """Un resumen por año de ingreso, del más reciente al más antiguo.

    Con `desde`, sólo los socios que ingresaron ese año o después.
    """
    primera_fecha = "" if desde is None else f"{desde:04d}-01-01"
    return [
        ResumenDelAnio(int(fila["anio"]), fila["socios"], fila["mejor"])
        for fila in conexion.execute(CONSULTA, (primera_fecha,))
    ]
