class LoteInexistente(Exception):
    """No hay un lote con ese número."""


class LoteConApartados(Exception):
    """El lote tiene apartados que faltan de entregar."""


def dar_de_baja(conexion, lote, quien):
    with conexion:
        pendientes = conexion.execute(
            "SELECT COUNT(*) FROM apartados WHERE lote = ? AND estado = 'pendiente'", (lote,)
        ).fetchone()[0]
        if pendientes:
            raise LoteConApartados(lote)
        conexion.execute("DELETE FROM etiquetas WHERE lote = ?", (lote,))
        quitados = conexion.execute("DELETE FROM lotes WHERE id = ?", (lote,)).rowcount
        if quitados == 0:
            raise LoteInexistente(lote)
        conexion.execute("INSERT INTO bitacora (lote, quien) VALUES (?, ?)", (lote, quien))
