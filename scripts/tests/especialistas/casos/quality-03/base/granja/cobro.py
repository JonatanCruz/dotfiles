# Desde cuántos kilos vale cada precio por kilo, del mayor al menor.
PRECIOS = ((50, 3990), (10, 4500), (1, 5000))
MINIMO = 12000
PORCENTAJE_DE_TEMPORADA = 85


class PedidoInvalido(ValueError):
    """El pedido no llega a un kilo."""


def cobrar(kilos, dia, temporada=None):
    if kilos < 1:
        raise PedidoInvalido(kilos)
    precio = next(precio for desde, precio in PRECIOS if kilos >= desde)
    importe = kilos * precio
    if temporada is not None and temporada[0] <= dia <= temporada[1]:
        importe = (importe * PORCENTAJE_DE_TEMPORADA + 50) // 100
    return max(importe, MINIMO)
