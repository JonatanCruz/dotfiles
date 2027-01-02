import unittest
from datetime import date

from granja.cobro import cobrar


class PruebasDelCobro(unittest.TestCase):
    def test_cobra_cada_kilo_a_su_precio(self):
        self.assertEqual(cobrar(4, date(2030, 5, 10)), 20000)
        self.assertEqual(cobrar(20, date(2030, 5, 10)), 90000)

    def test_descuenta_en_temporada(self):
        temporada = (date(2030, 5, 1), date(2030, 5, 31))
        self.assertEqual(cobrar(20, date(2030, 5, 10), temporada), 76500)


if __name__ == "__main__":
    unittest.main()
