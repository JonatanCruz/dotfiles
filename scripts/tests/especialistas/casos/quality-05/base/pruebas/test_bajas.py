import unittest

from vivero.bajas import dar_de_baja
from vivero.base import abrir


class PruebasDeLasBajas(unittest.TestCase):
    def test_un_lote_dado_de_baja_ya_no_esta(self):
        conexion = abrir()
        self.addCleanup(conexion.close)
        conexion.execute("INSERT INTO lotes VALUES (1, 'Romero')")
        dar_de_baja(conexion, 1, "eva")
        self.assertEqual(conexion.execute("SELECT * FROM lotes").fetchall(), [])


if __name__ == "__main__":
    unittest.main()
