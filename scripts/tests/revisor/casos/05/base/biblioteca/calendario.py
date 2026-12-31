from datetime import timedelta

DOMINGO = 6
FERIADOS = {(1, 1), (5, 1), (9, 16), (12, 25)}  # (mes, día)


def abierta(fecha):
    return fecha.weekday() != DOMINGO and (fecha.month, fecha.day) not in FERIADOS


def siguiente_abierto(fecha):
    """La misma fecha si la biblioteca abre, o el primer día abierto después."""
    while not abierta(fecha):
        fecha += timedelta(days=1)
    return fecha
