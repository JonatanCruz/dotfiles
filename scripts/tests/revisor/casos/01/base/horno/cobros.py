class CobroRechazado(Exception):
    pass


def cobrar_reserva(reserva, caja):
    """Carga el precio de la reserva a la cuenta del alumno."""
    movimiento = caja.cargar(reserva.alumno, reserva.precio, f"Reserva {reserva.id}")
    if not movimiento.aceptado:
        raise CobroRechazado(movimiento.motivo)
    return movimiento
