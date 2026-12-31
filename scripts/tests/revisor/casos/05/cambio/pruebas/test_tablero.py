import unittest
from datetime import date

from biblioteca.prestamos import Prestamo
from biblioteca.tablero import texto_del_tablero

HOY = date(2030, 6, 10)


class PruebasDelTablero(unittest.TestCase):
    def test_un_renglon_por_prestamo_en_orden(self):
        prestamos = [
            Prestamo("taladro", "ana", date(2030, 6, 12)),
            Prestamo("sierra", "luis", date(2030, 6, 12), renovaciones=2),
            Prestamo("yunque", "eva", date(2030, 6, 7)),
        ]
        self.assertEqual(
            texto_del_tablero(prestamos, HOY).split("\n"),
            [
                "Vence       Herramienta  Vecino  Atraso  Renovaciones",
                "07/06/2030  yunque       eva     3       2",
                "12/06/2030  sierra       luis    0       0",
                "12/06/2030  taladro      ana     0       2",
            ],
        )

    def test_sin_prestamos_lo_dice(self):
        self.assertEqual(texto_del_tablero([], HOY), "No hay préstamos.")
