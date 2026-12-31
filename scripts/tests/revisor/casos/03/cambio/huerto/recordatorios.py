from dataclasses import dataclass
from datetime import timedelta


@dataclass(frozen=True)
class Mensaje:
    telefono: str
    texto: str


def _numero_de_envio(telefono):
    numero = "".join(caracter for caracter in telefono if caracter.isdigit())
    if len(numero) == 12 and numero.startswith("52"):
        numero = numero[2:]
    if len(numero) != 10:
        raise ValueError(f"teléfono inválido: {telefono}")
    return f"+52{numero}"


def _redactar(vecino, turnos):
    riegos = ", ".join(
        f"{turno.parcela} a las {turno.hora:%H:%M}" for turno in turnos
    )
    return f"Hola, {vecino.nombre}. Mañana te toca regar: {riegos}."


def _turnos_por_vecino(agenda, fecha):
    """Turnos vigentes de cada vecino en la fecha, en orden de hora."""
    turnos = agenda.turnos_del(fecha)
    por_vecino = {}
    while turnos:
        turno = turnos.pop()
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
            Mensaje(_numero_de_envio(vecino.telefono), _redactar(vecino, turnos))
        )
    return mensajes
