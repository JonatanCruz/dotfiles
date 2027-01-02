import hashlib
import secrets

DURACION = 30 * 60


class CodigoInvalido(Exception):
    """El código no existe o ya venció."""


def _huella(codigo):
    return hashlib.sha256(codigo.encode()).hexdigest()


class Recuperaciones:
    """Los códigos pedidos. Se guarda su huella: quien lea lo guardado no puede usarlos."""

    def __init__(self, reloj):
        self._reloj = reloj
        self._pedidas = {}

    def emitir(self, correo):
        codigo = secrets.token_urlsafe(32)
        self._pedidas[_huella(codigo)] = (correo, self._reloj() + DURACION)
        return codigo

    def correo_de(self, codigo):
        correo, vence = self._pedidas.get(_huella(codigo), (None, 0))
        if self._reloj() >= vence:
            self._pedidas.pop(_huella(codigo), None)
            raise CodigoInvalido()
        return correo
