import unittest
from datetime import datetime, timedelta, timezone

from horno.caja import Caja
from horno.cancelaciones import Cancelacion, Cancelaciones, ReservaYaCancelada
from horno.reservas import CANCELADA, Reserva, Reservas

INICIO = datetime(2030, 5, 10, 15, tzinfo=timezone.utc)


class PruebasDeCancelaciones(unittest.TestCase):
    def setUp(self):
        self.reservas = Reservas()
        self.caja = Caja(["ana"])
        self.cancelaciones = Cancelaciones(self.reservas, self.caja)
        self.reserva = Reserva("r1", "ana", INICIO, 90001)
        self.reservas.agregar(self.reserva)

    def cancelar_con(self, **anticipacion):
        return self.cancelaciones.cancelar("r1", INICIO - timedelta(**anticipacion))

    def test_abona_segun_la_anticipacion(self):
        casos = [
            (timedelta(days=3), 90001),
            (timedelta(hours=48), 90001),
            (timedelta(hours=47, minutes=59), 45000),
            (timedelta(hours=12), 45000),
            (timedelta(hours=11, minutes=59), 0),
        ]
        for anticipacion, abono in casos:
            with self.subTest(anticipacion=anticipacion):
                self.setUp()
                hecha = self.cancelaciones.cancelar("r1", INICIO - anticipacion)
                self.assertEqual(hecha.abono, abono)
                self.assertEqual(self.caja.saldos, {"ana": abono})
                self.assertEqual(len(self.caja.movimientos), 1 if abono else 0)
                self.assertEqual(self.reserva.estado, CANCELADA)

    def test_no_se_cancela_dos_veces(self):
        self.cancelar_con(days=3)
        with self.assertRaises(ReservaYaCancelada):
            self.cancelar_con(days=3)
        self.assertEqual(len(self.caja.movimientos), 1)

    def test_conserva_las_cancelaciones_hechas(self):
        self.cancelar_con(days=3)
        momento = INICIO - timedelta(days=3)
        self.assertEqual(
            self.cancelaciones.hechas(), (Cancelacion("r1", "ana", INICIO, momento, 90001),)
        )
