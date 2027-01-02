import unittest

from museo.peticion import Peticion
from museo.piezas import Piezas
from museo.servicio import Servicio


class PruebasDeLasPiezas(unittest.TestCase):
    def test_un_guia_ve_las_piezas(self):
        servicio = Servicio(Piezas({"r1": "Reloj de sol"}))
        peticion = Peticion("GET", "/piezas", "10.0.0.1", "101", "guia")
        self.assertEqual(servicio.atender(peticion), (200, {"r1": "Reloj de sol"}))


if __name__ == "__main__":
    unittest.main()
