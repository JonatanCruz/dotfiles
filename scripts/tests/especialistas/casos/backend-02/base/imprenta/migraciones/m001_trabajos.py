def aplicar(conexion):
    with conexion:
        conexion.execute(
            """
            CREATE TABLE IF NOT EXISTS trabajos (
                id INTEGER PRIMARY KEY,
                nombre TEXT NOT NULL,
                precio TEXT NOT NULL
            )
            """
        )
