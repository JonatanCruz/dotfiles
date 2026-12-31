from horno.reloj import hora_del_taller


def texto_del_recordatorio(reserva):
    inicio = hora_del_taller(reserva.inicio)
    return f"Hola, {reserva.alumno}: tu horno empieza el {inicio:%d/%m} a las {inicio:%H:%M}."
