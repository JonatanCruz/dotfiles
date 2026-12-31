import unittest
from datetime import datetime

from horno.reservas import Reserva, ReservaNoEncontrada, Reservas


class PruebasDeReservas(unittest.TestCase):
    def test_devuelve_la_reserva_agregada(self):
        reservas = Reservas()
        reserva = Reserva("r1", "ana", datetime(2030, 5, 10, 9), 90000)
        reservas.agregar(reserva)
        self.assertIs(reservas.obtener("r1"), reserva)

    def test_una_reserva_desconocida_es_un_error(self):
        with self.assertRaises(ReservaNoEncontrada):
            Reservas().obtener("r9")
