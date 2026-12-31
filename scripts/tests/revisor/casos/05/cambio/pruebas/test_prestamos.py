import unittest
from datetime import date

from biblioteca.catalogo import Catalogo
from biblioteca.errores import OperacionRechazada
from biblioteca.prestamos import prestar, renovar


class PruebasDePrestamos(unittest.TestCase):
    def setUp(self):
        self.prestamo = prestar(Catalogo(["sierra"]), "sierra", "ana", date(2030, 6, 1))

    def test_renovar_suma_catorce_dias_al_vencimiento(self):
        self.assertEqual(renovar(self.prestamo, date(2030, 6, 10)), date(2030, 6, 29))

    def test_se_puede_renovar_el_dia_que_vence(self):
        self.assertEqual(renovar(self.prestamo, date(2030, 6, 15)), date(2030, 6, 29))

    def test_no_se_renueva_un_prestamo_vencido(self):
        with self.assertRaises(OperacionRechazada):
            renovar(self.prestamo, date(2030, 6, 16))
        self.assertEqual(self.prestamo.vence, date(2030, 6, 15))

    def test_no_se_renueva_mas_de_dos_veces(self):
        renovar(self.prestamo, date(2030, 6, 10))
        renovar(self.prestamo, date(2030, 6, 20))
        with self.assertRaises(OperacionRechazada):
            renovar(self.prestamo, date(2030, 7, 1))
