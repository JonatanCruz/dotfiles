import unittest
from datetime import datetime, timedelta

from horno.caja import Caja
from horno.cancelaciones import Cancelaciones, ReservaYaCancelada
from horno.reservas import CANCELADA, Reserva, Reservas

INICIO = datetime(2030, 5, 10, 9)


class PruebasDeCancelaciones(unittest.TestCase):
    def setUp(self):
        self.reservas = Reservas()
        self.caja = Caja()
        self.cancelaciones = Cancelaciones(self.reservas, self.caja)
        self.reserva = Reserva("r1", "ana", INICIO, 90001)
        self.reservas.agregar(self.reserva)

    def cancelar_con(self, **anticipacion):
        return self.cancelaciones.cancelar("r1", INICIO - timedelta(**anticipacion))

    def test_con_tres_dias_abona_todo(self):
        self.assertEqual(self.cancelar_con(days=3), 90001)
        self.assertEqual(self.reserva.estado, CANCELADA)
        self.assertEqual(
            self.caja.movimientos, [("ana", 90001, "Cancelación de la reserva r1")]
        )

    def test_con_un_dia_abona_la_mitad_hacia_abajo(self):
        self.assertEqual(self.cancelar_con(days=1), 45000)

    def test_con_doce_horas_abona_la_mitad(self):
        self.assertEqual(self.cancelar_con(hours=12), 45000)

    def test_con_menos_de_doce_horas_no_abona(self):
        self.assertEqual(self.cancelar_con(hours=11, minutes=59), 0)
        self.assertEqual(self.reserva.estado, CANCELADA)
        self.assertEqual(self.caja.movimientos, [])

    def test_no_se_cancela_dos_veces(self):
        self.cancelar_con(days=3)
        with self.assertRaises(ReservaYaCancelada):
            self.cancelar_con(days=3)
        self.assertEqual(len(self.caja.movimientos), 1)
