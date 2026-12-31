def dias_de_atraso(prestamo, hoy):
    """Días desde el vencimiento."""
    return (hoy - prestamo.vence).days
