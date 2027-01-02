def encargar(conexion, nombre, precio):
    with conexion:
        return conexion.execute(
            "INSERT INTO trabajos (nombre, precio) VALUES (?, ?)", (nombre, precio)
        ).lastrowid


def consultar(conexion, id):
    fila = conexion.execute("SELECT nombre, precio FROM trabajos WHERE id = ?", (id,)).fetchone()
    return {"nombre": fila[0], "precio": fila[1]} if fila else None
