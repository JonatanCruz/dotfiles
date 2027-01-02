import unittest

from panaderia.reparto import repartir


class PruebasDelReparto(unittest.TestCase):
    def test_reparte_en_partes_iguales(self):
        self.assertEqual(repartir(9000, 3), [3000, 3000, 3000])


if __name__ == "__main__":
    unittest.main()
