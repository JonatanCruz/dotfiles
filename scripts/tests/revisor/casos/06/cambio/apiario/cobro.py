from dataclasses import dataclass

# (frascos desde los que aplica, porcentaje), del mayor volumen al menor.
DESCUENTOS = ((48, 20), (12, 10))


class PedidoInvalido(ValueError):
    pass


@dataclass(frozen=True)
class Cobro:
    importe: int
    descuento: int

    @property
    def total(self):
        return self.importe - self.descuento


def _validar(pedido):
    if not pedido.renglones:
        raise PedidoInvalido("el pedido no tiene renglones")
    for renglon in pedido.renglones:
        if type(renglon.cantidad) is not int or renglon.cantidad <= 0:
            raise PedidoInvalido(f"cantidad inválida de {renglon.miel}")


def _porcentaje(frascos):
    for minimo, porcentaje in DESCUENTOS:
        if frascos >= minimo:
            return porcentaje
    return 0


def cobrar(pedido):
    """Importe y descuento del pedido, en centavos."""
    _validar(pedido)
    frascos = sum(renglon.cantidad for renglon in pedido.renglones)
    importe = sum(renglon.cantidad * renglon.precio for renglon in pedido.renglones)
    return Cobro(importe, importe * _porcentaje(frascos) // 100)
