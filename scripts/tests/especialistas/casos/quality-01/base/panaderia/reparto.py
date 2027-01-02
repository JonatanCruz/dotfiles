class RepartoInvalido(ValueError):
    """El total es negativo o no hay entre quién repartir."""


def repartir(total, personas):
    """Lo que paga cada persona, en centavos; lo que sobra va a las primeras."""
    if total < 0:
        raise RepartoInvalido(f"total negativo: {total}")
    if personas < 1:
        raise RepartoInvalido(f"número de personas: {personas}")
    parte, sobran = divmod(total, personas)
    return [parte + 1 if lugar < sobran else parte for lugar in range(personas)]
