from biblioteca.atrasos import dias_de_atraso
from biblioteca.renovaciones import renovaciones_restantes

ENCABEZADO = ("Vence", "Herramienta", "Vecino", "Atraso", "Renovaciones")


def _fila(prestamo, hoy):
    return (
        f"{prestamo.vence:%d/%m/%Y}",
        prestamo.herramienta,
        prestamo.vecino,
        str(max(0, dias_de_atraso(prestamo, hoy))),
        str(renovaciones_restantes(prestamo)),
    )


def _alinear(filas):
    """Columnas del ancho de su celda más larga, separadas por dos espacios."""
    anchos = [max(len(celda) for celda in columna) for columna in zip(*filas)]
    return [
        "  ".join(celda.ljust(ancho) for celda, ancho in zip(fila, anchos)).rstrip()
        for fila in filas
    ]


def texto_del_tablero(prestamos, hoy):
    """Un renglón por préstamo, por vencimiento y luego por herramienta."""
    ordenados = sorted(
        prestamos, key=lambda prestamo: (prestamo.vence, prestamo.herramienta)
    )
    if not ordenados:
        return "No hay préstamos."
    return "\n".join(
        _alinear([ENCABEZADO, *(_fila(prestamo, hoy) for prestamo in ordenados)])
    )
