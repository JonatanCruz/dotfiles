from dataclasses import dataclass
from datetime import timedelta

DIAS_DE_AVISO = 3


@dataclass(frozen=True)
class Vencimientos:
    vencidos: tuple
    por_vencer: tuple


def _por_vencimiento(prestamos):
    return tuple(
        sorted(prestamos, key=lambda prestamo: (prestamo.vence, prestamo.herramienta))
    )


def vencimientos(prestamos, hoy):
    """Separa los préstamos vencidos de los que vencen de hoy a DIAS_DE_AVISO días."""
    prestamos = list(prestamos)
    limite = hoy + timedelta(days=DIAS_DE_AVISO)
    return Vencimientos(
        vencidos=_por_vencimiento(p for p in prestamos if p.vence < hoy),
        por_vencer=_por_vencimiento(p for p in prestamos if hoy <= p.vence <= limite),
    )


def _seccion(titulo, prestamos):
    if not prestamos:
        return [f"{titulo}: ninguno"]
    renglones = [
        f"  {prestamo.vence:%d/%m} {prestamo.herramienta} ({prestamo.vecino})"
        for prestamo in prestamos
    ]
    return [f"{titulo}:", *renglones]


def texto_del_tablero(prestamos, hoy):
    grupos = vencimientos(prestamos, hoy)
    return "\n".join(
        _seccion("Vencidos", grupos.vencidos)
        + _seccion("Por vencer", grupos.por_vencer)
    )
