import unittest

from apiario.etiquetas import etiqueta


class PruebasDeEtiquetas(unittest.TestCase):
    def test_lleva_la_miel_y_el_precio(self):
        self.assertEqual(etiqueta("azahar", 123405), "Miel de azahar\n$1,234.05")
