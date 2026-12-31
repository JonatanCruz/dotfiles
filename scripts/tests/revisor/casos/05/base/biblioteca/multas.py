from biblioteca.atrasos import dias_de_atraso

POR_DIA = 500
TOPE = 10000


def multa(prestamo, hoy):
    """Centavos que debe el préstamo."""
    dias = dias_de_atraso(prestamo, hoy)
    return min(dias * POR_DIA, TOPE) if dias > 0 else 0
