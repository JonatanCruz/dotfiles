import io
import unittest
from datetime import date

from biblioteca.prestamos import Prestamo
from biblioteca.respaldo import guardar, leer


class PruebasDelRespaldo(unittest.TestCase):
    def test_lee_lo_que_guardo(self):
        prestamos = [Prestamo("sierra", "ana", date(2030, 6, 17))]
        archivo = io.StringIO()
        guardar(prestamos, archivo)
        archivo.seek(0)
        self.assertEqual(leer(archivo), prestamos)
