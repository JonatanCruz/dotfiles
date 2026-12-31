from dataclasses import dataclass


@dataclass(frozen=True)
class Movimiento:
    alumno: str
    centavos: int
    concepto: str
    aceptado: bool = True
    motivo: str = ""


class Caja:
    """Cuentas de los alumnos. Un movimiento que no se puede hacer vuelve sin aceptar."""

    def __init__(self, cuentas=(), abierta=True):
        self.abierta = abierta
        self.saldos = {alumno: 0 for alumno in cuentas}
        self.movimientos = []

    def cargar(self, alumno, centavos, concepto):
        return self._mover(alumno, -centavos, concepto)

    def abonar(self, alumno, centavos, concepto):
        return self._mover(alumno, centavos, concepto)

    def _mover(self, alumno, centavos, concepto):
        motivo = self._motivo_de_rechazo(alumno)
        if motivo:
            return Movimiento(alumno, centavos, concepto, aceptado=False, motivo=motivo)
        movimiento = Movimiento(alumno, centavos, concepto)
        self.saldos[alumno] += centavos
        self.movimientos.append(movimiento)
        return movimiento

    def _motivo_de_rechazo(self, alumno):
        if not self.abierta:
            return "la caja está cerrada"
        if alumno not in self.saldos:
            return f"{alumno} no tiene cuenta"
        return ""
