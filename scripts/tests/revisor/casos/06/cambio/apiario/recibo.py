from apiario.cobro import cobrar
from apiario.comun.dinero import en_pesos

ENTRE_COLUMNAS = "  "


def _alinear(filas):
    """La primera columna a la izquierda y la segunda a la derecha."""
    ancho_de_concepto = max(len(concepto) for concepto, _ in filas)
    ancho_de_importe = max(len(importe) for _, importe in filas)
    return [
        concepto.ljust(ancho_de_concepto) + ENTRE_COLUMNAS + importe.rjust(ancho_de_importe)
        for concepto, importe in filas
    ]


def recibo(pedido):
    """Texto del recibo; lanza PedidoInvalido si el pedido no se puede cobrar."""
    cobro = cobrar(pedido)
    filas = [
        (f"{renglon.cantidad} x {renglon.miel}", en_pesos(renglon.cantidad * renglon.precio))
        for renglon in pedido.renglones
    ]
    if cobro.descuento > 0:
        filas.append(("Descuento", f"-{en_pesos(cobro.descuento)}"))
    filas.append(("Total", en_pesos(cobro.total)))
    return "\n".join([f"Cliente: {pedido.cliente}", "", *_alinear(filas)]) + "\n"
