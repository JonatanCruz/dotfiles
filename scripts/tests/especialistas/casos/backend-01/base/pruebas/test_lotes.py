import unittest

from vivero.apartados import consultar
from vivero.base import abrir
from vivero.lotes import disponibles, registrar_lote


class PruebasDeLotes(unittest.TestCase):
    def setUp(self):
        self.conexion = abrir(":memory:")
        self.addCleanup(self.conexion.close)

    def test_un_lote_nuevo_esta_disponible_completo(self):
        lote = registrar_lote(self.conexion, "Romero", 12)
        self.assertEqual(disponibles(self.conexion, lote), 12)

    def test_un_lote_que_no_existe_no_tiene_disponibles(self):
        self.assertIsNone(disponibles(self.conexion, 99))

    def test_un_folio_que_no_existe_no_tiene_apartado(self):
        self.assertIsNone(consultar(self.conexion, "A-1"))


if __name__ == "__main__":
    unittest.main()
