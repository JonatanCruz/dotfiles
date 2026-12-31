from dataclasses import dataclass
from datetime import date, timedelta

PLAZO = timedelta(days=14)


@dataclass
class Prestamo:
    herramienta: str
    vecino: str
    vence: date


def prestar(catalogo, herramienta, vecino, hoy):
    catalogo.prestar(herramienta)
    return Prestamo(herramienta, vecino, hoy + PLAZO)
