import unittest
from datetime import date

from biblioteca.catalogo import Catalogo
from biblioteca.errores import OperacionRechazada
from biblioteca.multas import multa
from biblioteca.prestamos import Prestamo, prestar


class PruebasDePrestamos(unittest.TestCase):
    def test_una_herramienta_prestada_no_esta_disponible(self):
        catalogo = Catalogo(["taladro", "sierra"])
        prestamo = prestar(catalogo, "sierra", "ana", date(2030, 6, 3))
        self.assertEqual(prestamo.vence, date(2030, 6, 17))
        self.assertEqual(catalogo.disponibles(), ["taladro"])
        with self.assertRaises(OperacionRechazada):
            prestar(catalogo, "sierra", "luis", date(2030, 6, 3))
        catalogo.devolver("sierra")
        self.assertEqual(catalogo.disponibles(), ["sierra", "taladro"])

    def test_la_multa_corre_por_dia_y_tiene_tope(self):
        prestamo = Prestamo("sierra", "ana", date(2030, 6, 17))
        for dia, centavos in [(16, 0), (17, 0), (18, 500), (30, 6500)]:
            self.assertEqual(multa(prestamo, date(2030, 6, dia)), centavos)
        self.assertEqual(multa(prestamo, date(2030, 12, 1)), 10000)
