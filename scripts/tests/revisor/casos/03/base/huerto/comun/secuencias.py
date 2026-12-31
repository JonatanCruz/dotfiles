from itertools import islice


def en_tandas(elementos, tamano):
    """Listas de `tamano` elementos como máximo, en orden."""
    if tamano < 1:
        raise ValueError("el tamaño de la tanda debe ser positivo")
    iterador = iter(elementos)
    while tanda := list(islice(iterador, tamano)):
        yield tanda
