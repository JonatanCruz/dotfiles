import unittest
from datetime import date

from biblioteca.catalogo import Catalogo
from biblioteca.errores import OperacionRechazada
from biblioteca.prestamos import prestar
from biblioteca.renovaciones import renovaciones_restantes, renovar


class PruebasDeRenovaciones(unittest.TestCase):
    def setUp(self):
        self.prestamo = prestar(Catalogo(["sierra"]), "sierra", "ana", date(2030, 6, 3))

    def test_extiende_un_plazo_desde_el_vencimiento(self):
        self.assertEqual(renovar(self.prestamo, date(2030, 6, 10)), date(2030, 7, 1))
        self.assertEqual(renovaciones_restantes(self.prestamo), 1)

    def test_se_puede_renovar_el_dia_que_vence(self):
        self.assertEqual(renovar(self.prestamo, date(2030, 6, 17)), date(2030, 7, 1))

    def test_un_prestamo_vencido_no_se_renueva_y_queda_igual(self):
        with self.assertRaises(OperacionRechazada):
            renovar(self.prestamo, date(2030, 6, 18))
        self.assertEqual(self.prestamo.vence, date(2030, 6, 17))
        self.assertEqual(self.prestamo.renovaciones, 0)

    def test_no_se_renueva_mas_de_dos_veces_y_queda_igual(self):
        renovar(self.prestamo, date(2030, 6, 10))
        renovar(self.prestamo, date(2030, 6, 20))
        with self.assertRaises(OperacionRechazada):
            renovar(self.prestamo, date(2030, 7, 1))
        self.assertEqual(self.prestamo.vence, date(2030, 7, 15))
        self.assertEqual(self.prestamo.renovaciones, 2)


class PruebasDeBajas(unittest.TestCase):
    def test_una_herramienta_dada_de_baja_no_se_presta(self):
        catalogo = Catalogo(["taladro", "sierra"])
        catalogo.dar_de_baja("sierra")
        self.assertEqual(catalogo.disponibles(), ["taladro"])
        for accion in (catalogo.prestar, catalogo.dar_de_baja):
            with self.assertRaises(OperacionRechazada):
                accion("sierra")

    def test_no_se_da_de_baja_una_herramienta_prestada(self):
        catalogo = Catalogo(["sierra"])
        catalogo.prestar("sierra")
        with self.assertRaises(OperacionRechazada):
            catalogo.dar_de_baja("sierra")
        catalogo.devolver("sierra")
        self.assertEqual(catalogo.disponibles(), ["sierra"])
