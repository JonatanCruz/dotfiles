from dataclasses import dataclass
from datetime import date, timedelta

from biblioteca.calendario import siguiente_abierto

PLAZO = timedelta(days=14)


@dataclass
class Prestamo:
    herramienta: str
    vecino: str
    vence: date
    renovaciones: int = 0


def prestar(catalogo, herramienta, vecino, hoy):
    catalogo.prestar(herramienta)
    return Prestamo(herramienta, vecino, siguiente_abierto(hoy + PLAZO))
