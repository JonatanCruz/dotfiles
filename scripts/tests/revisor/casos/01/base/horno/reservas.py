from dataclasses import dataclass
from datetime import datetime

ACTIVA = "activa"
CANCELADA = "cancelada"


class ReservaNoEncontrada(Exception):
    pass


@dataclass
class Reserva:
    id: str
    alumno: str
    inicio: datetime
    precio: int
    estado: str = ACTIVA


class Reservas:
    def __init__(self):
        self._por_id = {}

    def agregar(self, reserva):
        self._por_id[reserva.id] = reserva

    def obtener(self, id_reserva):
        try:
            return self._por_id[id_reserva]
        except KeyError:
            raise ReservaNoEncontrada(id_reserva) from None
