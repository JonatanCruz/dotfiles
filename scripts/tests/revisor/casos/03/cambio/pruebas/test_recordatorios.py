import unittest
from datetime import date, time

from huerto.agenda import Agenda, Turno
from huerto.directorio import Directorio, Vecino
from huerto.recordatorios import Mensaje, recordatorios_para_manana

HOY = date(2030, 3, 4)
MANANA = date(2030, 3, 5)


class PruebasDeRecordatorios(unittest.TestCase):
    def setUp(self):
        self.agenda = Agenda()
        self.directorio = Directorio(
            [Vecino("v1", "Ana", "55 0000 0001"), Vecino("v2", "Luis", "+52 55 0000 0002")]
        )

    def recordar(self, *turnos):
        for turno in turnos:
            self.agenda.agregar(turno)
        return recordatorios_para_manana(self.agenda, self.directorio, HOY)

    def test_un_mensaje_por_vecino_con_sus_parcelas_en_orden(self):
        mensajes = self.recordar(
            Turno(MANANA, time(18), "A1", "v1"),
            Turno(MANANA, time(9), "C1", "v2"),
            Turno(MANANA, time(7, 30), "B2", "v1"),
        )
        self.assertEqual(
            mensajes,
            [
                Mensaje(
                    "v1",
                    "+525500000001",
                    "Hola, Ana. Mañana te toca regar: B2 a las 07:30 y A1 a las 18:00.",
                ),
                Mensaje(
                    "v2",
                    "+525500000002",
                    "Hola, Luis. Mañana te toca regar: C1 a las 09:00.",
                ),
            ],
        )

    def test_no_recuerda_los_turnos_cancelados(self):
        mensajes = self.recordar(Turno(MANANA, time(9), "C1", "v2", cancelado=True))
        self.assertEqual(mensajes, [])

    def test_no_recuerda_los_turnos_de_otro_dia(self):
        self.assertEqual(self.recordar(Turno(HOY, time(9), "C1", "v2")), [])
