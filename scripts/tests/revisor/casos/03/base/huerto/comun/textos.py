def enumerar(partes):
    """`a`, `a y b`, `a, b y c`."""
    partes = list(partes)
    if len(partes) < 2:
        return "".join(partes)
    return ", ".join(partes[:-1]) + " y " + partes[-1]
