def consultar(conexion, folio):
    """El apartado con sus renglones en el orden en que se pidieron, o None si no existe."""
    apartado = conexion.execute(
        "SELECT cliente FROM apartados WHERE folio = ?", (folio,)
    ).fetchone()
    if apartado is None:
        return None
    renglones = conexion.execute(
        "SELECT lote, cantidad FROM renglones WHERE folio = ? ORDER BY id", (folio,)
    ).fetchall()
    return {"folio": folio, "cliente": apartado[0], "renglones": renglones}
