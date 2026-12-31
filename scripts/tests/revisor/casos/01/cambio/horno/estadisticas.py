from collections import defaultdict
from dataclasses import dataclass


@dataclass(frozen=True)
class CancelacionesDeAlumno:
    alumno: str
    cantidad: int
    abonado: int


def por_alumno(cancelaciones):
    """Cuántas canceló cada alumno y cuánto se le abonó, en centavos."""
    abonos = defaultdict(list)
    for cancelacion in cancelaciones:
        abonos[cancelacion.alumno].append(cancelacion.abono)

    filas = [
        CancelacionesDeAlumno(alumno, len(suyos), sum(suyos))
        for alumno, suyos in abonos.items()
    ]
    return sorted(filas, key=lambda fila: (-fila.cantidad, fila.alumno))
