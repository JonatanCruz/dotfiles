import unittest
from datetime import datetime, timezone

from horno.caja import Caja
from horno.cobros import CobroRechazado, cobrar_reserva
from horno.recordatorios import texto_del_recordatorio
from horno.reservas import Reserva

RESERVA = Reserva("r1", "ana", datetime(2030, 5, 10, 15, tzinfo=timezone.utc), 90000)


class PruebasDeCobros(unittest.TestCase):
    def test_carga_el_precio_a_la_cuenta(self):
        caja = Caja(["ana"])
        cobrar_reserva(RESERVA, caja)
        self.assertEqual(caja.saldos, {"ana": -90000})

    def test_un_cobro_rechazado_es_un_error(self):
        with self.assertRaises(CobroRechazado):
            cobrar_reserva(RESERVA, Caja(["ana"], abierta=False))

    def test_el_recordatorio_dice_cuando_empieza(self):
        self.assertEqual(
            texto_del_recordatorio(RESERVA),
            "Hola, ana: tu horno empieza el 10/05 a las 09:00.",
        )
