from dataclasses import dataclass
from datetime import datetime, timedelta

from horno.reservas import CANCELADA

ABONO_COMPLETO = timedelta(hours=48)
ABONO_PARCIAL = timedelta(hours=12)


class ReservaYaCancelada(Exception):
    pass


@dataclass(frozen=True)
class Cancelacion:
    id_reserva: str
    alumno: str
    inicio: datetime
    momento: datetime
    abono: int


def porcentaje_de_abono(anticipacion):
    if anticipacion >= ABONO_COMPLETO:
        return 100
    if anticipacion >= ABONO_PARCIAL:
        return 50
    return 0


class Cancelaciones:
    """Cancela reservas y conserva las que canceló, en orden."""

    def __init__(self, reservas, caja):
        self._reservas = reservas
        self._caja = caja
        self._hechas = []

    def cancelar(self, id_reserva, ahora):
        reserva = self._reservas.obtener(id_reserva)
        if reserva.estado == CANCELADA:
            raise ReservaYaCancelada(id_reserva)

        porcentaje = porcentaje_de_abono(reserva.inicio - ahora)
        abono = reserva.precio * porcentaje // 100
        if abono > 0:
            self._caja.abonar(reserva.alumno, abono, f"Cancelación de {reserva.id}")
        reserva.estado = CANCELADA

        cancelacion = Cancelacion(
            id_reserva=reserva.id,
            alumno=reserva.alumno,
            inicio=reserva.inicio,
            momento=ahora,
            abono=abono,
        )
        self._hechas.append(cancelacion)
        return cancelacion

    def hechas(self):
        return tuple(self._hechas)
