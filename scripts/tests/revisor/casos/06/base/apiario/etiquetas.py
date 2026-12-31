from apiario.comun.dinero import en_pesos


def etiqueta(miel, precio):
    """Texto de la etiqueta de un frasco."""
    return f"Miel de {miel}\n{en_pesos(precio)}"
