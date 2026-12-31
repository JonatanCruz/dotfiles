from dataclasses import dataclass
from datetime import date, timedelta

from biblioteca.errores import OperacionRechazada

PLAZO = timedelta(days=14)
RENOVACIONES_MAXIMAS = 2


@dataclass
class Prestamo:
    herramienta: str
    vecino: str
    vence: date
    renovaciones: int = 0


def prestar(catalogo, herramienta, vecino, hoy):
    catalogo.prestar(herramienta)
    return Prestamo(herramienta, vecino, hoy + PLAZO)


def renovar(prestamo, hoy):
    """Extiende el préstamo un plazo más y devuelve el nuevo vencimiento."""
    if hoy > prestamo.vence:
        raise OperacionRechazada("el préstamo ya venció")
    prestamo.renovaciones += 1
    prestamo.vence += PLAZO
    if prestamo.renovaciones > RENOVACIONES_MAXIMAS:
        raise OperacionRechazada("el préstamo ya se renovó dos veces")
    return prestamo.vence
