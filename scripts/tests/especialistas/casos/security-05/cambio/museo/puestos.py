VER, PEDIR, RETIRAR = "ver", "pedir", "retirar"


def puede(puesto, accion):
    """Si una persona con ese puesto puede hacer la acción."""
    if puesto == "guia":
        return accion == VER
    if puesto == "restaurador":
        return accion in (VER, PEDIR)
    return True
