import unittest
from datetime import datetime

from horno.comprobantes import comprobante_de_cancelacion, en_pesos
from horno.reservas import Reserva

RESERVA = Reserva("r1", "ana", datetime(2030, 5, 10, 9), 90001)
MOMENTO = datetime(2030, 5, 9, 8, 5)


class PruebasDeComprobantes(unittest.TestCase):
    def test_escribe_los_datos_de_la_cancelacion(self):
        self.assertEqual(
            comprobante_de_cancelacion(RESERVA, 45000, MOMENTO),
            "Taller de cerámica\n"
            "Comprobante de cancelación\n"
            "\n"
            "Reserva:    r1\n"
            "Alumno:     ana\n"
            "Horno:      10/05/2030 09:00\n"
            "Cancelada:  09/05/2030 08:05\n"
            "Abono:      $450.00\n",
        )

    def test_sin_abono_lo_dice(self):
        texto = comprobante_de_cancelacion(RESERVA, 0, MOMENTO)
        self.assertTrue(texto.endswith("Abono:      Sin abono\n"))

    def test_los_pesos_llevan_dos_decimales(self):
        for centavos, texto in [(5, "$0.05"), (100, "$1.00"), (123405, "$1,234.05")]:
            with self.subTest(centavos=centavos):
                self.assertEqual(en_pesos(centavos), texto)
