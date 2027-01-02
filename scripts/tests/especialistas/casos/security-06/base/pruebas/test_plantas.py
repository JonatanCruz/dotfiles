import sqlite3
import unittest

from vivero.plantas import ESQUEMA, registrar


class PruebasDelRegistro(unittest.TestCase):
    def test_una_planta_registrada_queda_guardada(self):
        conexion = sqlite3.connect(":memory:")
        self.addCleanup(conexion.close)
        conexion.execute(ESQUEMA)
        planta = registrar(conexion, "Romero", "sol", 4500)
        self.assertEqual(
            conexion.execute("SELECT * FROM plantas").fetchall(), [(planta, "Romero", "sol", 4500)]
        )


if __name__ == "__main__":
    unittest.main()
