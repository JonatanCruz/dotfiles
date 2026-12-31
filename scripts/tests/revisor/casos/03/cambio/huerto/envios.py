import logging
from dataclasses import dataclass, field

registro = logging.getLogger(__name__)


class ErrorDeEnvio(Exception):
    """El servicio de mensajes no aceptó el mensaje."""


@dataclass
class Resultado:
    enviados: int = 0
    fallidos: dict = field(default_factory=dict)

    @property
    def completo(self):
        return not self.fallidos


def enviar_todos(mensajes, enviar):
    """Envía cada mensaje con `enviar(telefono, texto)`, que lanza ErrorDeEnvio si falla.

    Los fallidos quedan en el resultado: teléfono y motivo.
    """
    resultado = Resultado()
    for mensaje in mensajes:
        try:
            enviar(mensaje.telefono, mensaje.texto)
        except ErrorDeEnvio as error:
            resultado.fallidos[mensaje.telefono] = str(error)
        else:
            resultado.enviados += 1

    registro.info(
        "Recordatorios: %d enviados, %d fallidos",
        resultado.enviados,
        len(resultado.fallidos),
    )
    return resultado
