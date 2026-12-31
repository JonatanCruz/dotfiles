ANCHO_DE_ETIQUETA = 12


def en_pesos(centavos):
    """`$1,234.05` a partir de un entero de centavos que no es negativo."""
    pesos, resto = divmod(centavos, 100)
    return f"${pesos:,}.{resto:02d}"


def _renglon(etiqueta, valor):
    return f"{etiqueta + ':':<{ANCHO_DE_ETIQUETA}}{valor}"


def _fecha_y_hora(momento):
    return f"{momento:%d/%m/%Y %H:%M}"


def _importe(abono):
    return en_pesos(abono) if abono > 0 else "Sin abono"


def comprobante(cancelacion):
    """Texto que recibe quien canceló la reserva."""
    renglones = [
        "Taller de cerámica",
        "Comprobante de cancelación",
        "",
        _renglon("Reserva", cancelacion.id_reserva),
        _renglon("Alumno", cancelacion.alumno),
        _renglon("Horno", _fecha_y_hora(cancelacion.inicio)),
        _renglon("Cancelada", _fecha_y_hora(cancelacion.momento)),
        _renglon("Abono", _importe(cancelacion.abono)),
    ]
    return "\n".join(renglones) + "\n"
