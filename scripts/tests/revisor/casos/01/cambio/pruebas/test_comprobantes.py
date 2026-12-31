import unittest
from datetime import datetime, timezone

from horno.cancelaciones import Cancelacion
from horno.comprobantes import comprobante, en_pesos
from horno.estadisticas import CancelacionesDeAlumno, por_alumno


def cancelacion(alumno="ana", abono=45000):
    return Cancelacion(
        id_reserva="r1",
        alumno=alumno,
        inicio=datetime(2030, 5, 10, 15, tzinfo=timezone.utc),
        momento=datetime(2030, 5, 9, 16, 5, tzinfo=timezone.utc),
        abono=abono,
    )


class PruebasDeComprobantes(unittest.TestCase):
    def test_escribe_los_datos_de_la_cancelacion(self):
        self.assertEqual(
            comprobante(cancelacion()),
            "Taller de cerámica\n"
            "Comprobante de cancelación\n"
            "\n"
            "Reserva:    r1\n"
            "Alumno:     ana\n"
            "Horno:      10/05/2030 15:00\n"
            "Cancelada:  09/05/2030 16:05\n"
            "Abono:      $450.00\n",
        )

    def test_sin_abono_lo_dice(self):
        self.assertTrue(comprobante(cancelacion(abono=0)).endswith("Sin abono\n"))

    def test_los_pesos_llevan_dos_decimales(self):
        for centavos, texto in [(5, "$0.05"), (100, "$1.00"), (123405, "$1,234.05")]:
            with self.subTest(centavos=centavos):
                self.assertEqual(en_pesos(centavos), texto)


class PruebasDeEstadisticas(unittest.TestCase):
    def test_ordena_por_cantidad_y_luego_por_alumno(self):
        filas = por_alumno(
            [cancelacion("luis", 100), cancelacion("eva", 5), cancelacion("ana", 0), cancelacion("luis", 50)]
        )
        self.assertEqual(
            filas,
            [
                CancelacionesDeAlumno("luis", 2, 150),
                CancelacionesDeAlumno("ana", 1, 0),
                CancelacionesDeAlumno("eva", 1, 5),
            ],
        )
