import logging
from dataclasses import dataclass, field

from huerto.canal import EnvioRechazado
from huerto.recordatorios import recordatorios_para_manana

registro = logging.getLogger(__name__)

MENSAJES_POR_TANDA = 30


@dataclass
class Resultado:
    enviados: int = 0
    fallidos: dict = field(default_factory=dict)

    @property
    def completo(self):
        return not self.fallidos


def _partir(mensajes, cantidad):
    return [
        mensajes[inicio : inicio + cantidad]
        for inicio in range(0, len(mensajes), cantidad)
    ]


def _enviar_tanda(tanda, canal, resultado):
    """Envía la tanda; un mensaje rechazado no detiene a los demás."""
    for mensaje in tanda:
        try:
            canal.enviar(mensaje.telefono, mensaje.texto)
        except EnvioRechazado as error:
            resultado.fallidos[mensaje.telefono] = str(error)
        else:
            resultado.enviados += 1


def tarea_de_recordatorios(agenda, directorio, canal, hoy, pausar):
    """Tarea diaria: recuerda los turnos de mañana. `pausar()` espera entre tandas."""
    mensajes = recordatorios_para_manana(agenda, directorio, hoy)
    resultado = Resultado()
    for numero, tanda in enumerate(_partir(mensajes, MENSAJES_POR_TANDA)):
        if numero > 0:
            pausar()
        _enviar_tanda(tanda, canal, resultado)

    registro.info(
        "Recordatorios: %d enviados, %d fallidos",
        resultado.enviados,
        len(resultado.fallidos),
    )
    return resultado
