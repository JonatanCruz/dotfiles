ANCHO_DE_ETIQUETA = 12


def en_pesos(centavos):
    """`$1,234.05` a partir de un entero de centavos que no es negativo."""
    pesos, resto = divmod(centavos, 100)
    return f"${pesos:,}.{resto:02d}"


def _renglon(etiqueta, valor):
    return f"{etiqueta + ':':<{ANCHO_DE_ETIQUETA}}{valor}"


def comprobante_de_cancelacion(reserva, abono, momento):
    """Texto que recibe quien canceló la reserva."""
    if abono > 0:
        importe = en_pesos(abono)
    else:
        importe = "Sin abono"

    renglones = [
        "Taller de cerámica",
        "Comprobante de cancelación",
        "",
        _renglon("Reserva", reserva.id),
        _renglon("Alumno", reserva.alumno),
        _renglon("Horno", f"{reserva.inicio:%d/%m/%Y %H:%M}"),
        _renglon("Cancelada", f"{momento:%d/%m/%Y %H:%M}"),
        _renglon("Abono", importe),
    ]
    return "\n".join(renglones) + "\n"
