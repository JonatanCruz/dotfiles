import sqlite3
import unittest

from imprenta.migraciones import migrar
from imprenta.trabajos import consultar, encargar


class PruebasDeLaImprenta(unittest.TestCase):
    def setUp(self):
        self.conexion = sqlite3.connect(":memory:")
        self.addCleanup(self.conexion.close)
        migrar(self.conexion)

    def test_un_trabajo_encargado_se_consulta(self):
        trabajo = encargar(self.conexion, "Carteles", "1250.50")
        self.assertEqual(
            consultar(self.conexion, trabajo), {"nombre": "Carteles", "precio": "1250.50"}
        )

    def test_un_trabajo_que_no_existe(self):
        self.assertIsNone(consultar(self.conexion, 99))


if __name__ == "__main__":
    unittest.main()
