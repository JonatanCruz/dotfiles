def en_pesos(centavos):
    """`$1,234.05` a partir de un entero de centavos que no es negativo."""
    pesos, resto = divmod(centavos, 100)
    return f"${pesos:,}.{resto:02d}"
