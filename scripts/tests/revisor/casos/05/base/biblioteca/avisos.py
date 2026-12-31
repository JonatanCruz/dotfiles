from biblioteca.atrasos import dias_de_atraso

AVISOS = {
    -1: "mañana vence",
    0: "hoy vence",
    3: "lleva tres días vencido",
}


def avisos_del_dia(prestamos, hoy):
    """Vecino y texto de cada aviso que sale hoy."""
    avisos = []
    for prestamo in prestamos:
        aviso = AVISOS.get(dias_de_atraso(prestamo, hoy))
        if aviso is not None:
            avisos.append((prestamo.vecino, f"Tu préstamo de {prestamo.herramienta} {aviso}."))
    return avisos
