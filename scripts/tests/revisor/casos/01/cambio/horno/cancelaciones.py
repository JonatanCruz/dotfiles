import logging
from datetime import timedelta

from horno.caja import ErrorDeCaja
from horno.reservas import CANCELADA

registro = logging.getLogger(__name__)

ABONO_COMPLETO = timedelta(hours=48)
ABONO_PARCIAL = timedelta(hours=12)


class ReservaYaCancelada(Exception):
    pass


def porcentaje_de_abono(anticipacion):
    if anticipacion > ABONO_COMPLETO:
        return 100
    if anticipacion >= ABONO_PARCIAL:
        return 50
    return 0


class Cancelaciones:
    def __init__(self, reservas, caja):
        self._reservas = reservas
        self._caja = caja

    def cancelar(self, id_reserva, ahora):
        """Cancela la reserva y devuelve los centavos abonados."""
        reserva = self._reservas.obtener(id_reserva)
        if reserva.estado == CANCELADA:
            raise ReservaYaCancelada(id_reserva)

        porcentaje = porcentaje_de_abono(reserva.inicio - ahora)
        abono = reserva.precio * porcentaje // 100
        if abono > 0:
            concepto = f"Cancelación de la reserva {reserva.id}"
            try:
                self._caja.abonar(reserva.alumno, abono, concepto)
            except ErrorDeCaja as error:
                registro.warning("Abono de %s: %s", reserva.id, error)

        reserva.estado = CANCELADA
        return abono
