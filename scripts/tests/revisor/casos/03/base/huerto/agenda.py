from dataclasses import dataclass
from datetime import date, time


@dataclass(frozen=True)
class Turno:
    fecha: date
    hora: time
    parcela: str
    id_vecino: str
    cancelado: bool = False


class Agenda:
    def __init__(self):
        self._por_fecha = {}

    def agregar(self, turno):
        self._por_fecha.setdefault(turno.fecha, []).append(turno)

    def turnos_del(self, fecha):
        return tuple(self._por_fecha.get(fecha, ()))
