def registrar_lote(conexion, nombre, existencia):
    with conexion:
        return conexion.execute(
            "INSERT INTO lotes (nombre, existencia) VALUES (?, ?)", (nombre, existencia)
        ).lastrowid


def disponibles(conexion, lote):
    """Las macetas del lote que nadie ha apartado, o None si el lote no existe."""
    fila = conexion.execute(
        """
        SELECT existencia - (SELECT COALESCE(SUM(cantidad), 0) FROM renglones WHERE lote = lotes.id)
        FROM lotes WHERE id = ?
        """,
        (lote,),
    ).fetchone()
    return fila[0] if fila else None
