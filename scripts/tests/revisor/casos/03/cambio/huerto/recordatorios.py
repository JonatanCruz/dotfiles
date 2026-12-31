from dataclasses import dataclass
from datetime import timedelta

from huerto.comun.textos import enumerar
from huerto.contacto import telefono_internacional


@dataclass(frozen=True)
class Mensaje:
    id_vecino: str
    telefono: str
    texto: str


def _redactar(vecino, turnos):
    riegos = enumerar(f"{turno.parcela} a las {turno.hora:%H:%M}" for turno in turnos)
    return f"Hola, {vecino.nombre}. Mañana te toca regar: {riegos}."


def _turnos_por_vecino(agenda, fecha):
    """Turnos vigentes de cada vecino en la fecha, en orden de hora."""
    por_vecino = {}
    for turno in agenda.turnos_del(fecha):
        if not turno.cancelado:
            por_vecino.setdefault(turno.id_vecino, []).append(turno)
    return {
        id_vecino: sorted(suyos, key=lambda turno: (turno.hora, turno.parcela))
        for id_vecino, suyos in sorted(por_vecino.items())
    }


def recordatorios_para_manana(agenda, directorio, hoy):
    """Un mensaje por vecino con turnos vigentes mañana."""
    manana = hoy + timedelta(days=1)
    mensajes = []
    for id_vecino, turnos in _turnos_por_vecino(agenda, manana).items():
        vecino = directorio.obtener(id_vecino)
        mensajes.append(
            Mensaje(
                id_vecino,
                telefono_internacional(vecino.telefono),
                _redactar(vecino, turnos),
            )
        )
    return mensajes
