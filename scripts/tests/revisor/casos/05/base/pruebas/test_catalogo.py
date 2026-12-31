import unittest

from biblioteca.catalogo import Catalogo
from biblioteca.errores import OperacionRechazada


class PruebasDelCatalogo(unittest.TestCase):
    def test_una_herramienta_prestada_no_esta_disponible(self):
        catalogo = Catalogo(["taladro", "sierra"])
        self.assertEqual(catalogo.disponibles(), ("sierra", "taladro"))
        catalogo.prestar("sierra")
        self.assertEqual(catalogo.disponibles(), ("taladro",))
        catalogo.devolver("sierra")
        self.assertEqual(catalogo.disponibles(), ("sierra", "taladro"))

    def test_no_se_presta_dos_veces(self):
        catalogo = Catalogo(["sierra"])
        catalogo.prestar("sierra")
        with self.assertRaises(OperacionRechazada):
            catalogo.prestar("sierra")
