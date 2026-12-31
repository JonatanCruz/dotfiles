class EnvioRechazado(Exception):
    """El servicio de mensajes no aceptó el mensaje."""


class Canal:
    """Mensajes de texto. `transporte(telefono, texto)` lanza EnvioRechazado si falla."""

    def __init__(self, transporte):
        self._transporte = transporte
        self._enviadas = set()

    def enviar(self, telefono, texto, clave=None):
        if clave is not None and clave in self._enviadas:
            return
        self._transporte(telefono, texto)
        if clave is not None:
            self._enviadas.add(clave)
