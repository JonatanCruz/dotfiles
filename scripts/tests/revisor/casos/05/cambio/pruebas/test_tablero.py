import unittest
from datetime import date

from biblioteca.prestamos import Prestamo
from biblioteca.tablero import texto_del_tablero, vencimientos

HOY = date(2030, 6, 10)


def prestamo(herramienta, dia):
    return Prestamo(herramienta, "ana", date(2030, 6, dia))


class PruebasDelTablero(unittest.TestCase):
    def test_separa_vencidos_y_por_vencer(self):
        prestamos = [prestamo(f"h{dia:02d}", dia) for dia in (14, 13, 10, 9, 1)]
        grupos = vencimientos(prestamos, HOY)
        self.assertEqual([p.herramienta for p in grupos.vencidos], ["h01", "h09"])
        self.assertEqual([p.herramienta for p in grupos.por_vencer], ["h10", "h13"])

    def test_a_igual_vencimiento_ordena_por_herramienta(self):
        grupos = vencimientos([prestamo("taladro", 11), prestamo("sierra", 11)], HOY)
        self.assertEqual([p.herramienta for p in grupos.por_vencer], ["sierra", "taladro"])

    def test_escribe_las_dos_secciones(self):
        self.assertEqual(
            texto_del_tablero([prestamo("sierra", 11)], HOY),
            "Vencidos: ninguno\nPor vencer:\n  11/06 sierra (ana)",
        )
