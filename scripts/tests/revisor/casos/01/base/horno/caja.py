class ErrorDeCaja(Exception):
    """La caja no pudo registrar el movimiento."""


class Caja:
    def __init__(self, abierta=True):
        self.abierta = abierta
        self.movimientos = []

    def abonar(self, alumno, centavos, concepto):
        if not self.abierta:
            raise ErrorDeCaja("la caja está cerrada")
        self.movimientos.append((alumno, centavos, concepto))
