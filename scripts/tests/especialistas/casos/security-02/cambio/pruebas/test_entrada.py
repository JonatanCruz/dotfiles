import unittest

from club.cuentas import Cuentas
from club.recuperacion import Recuperaciones
from club.rutas import Rutas


class PruebasDeLaEntrada(unittest.TestCase):
    def setUp(self):
        cuentas = Cuentas()
        cuentas.crear("eva@example.com", "caballo-torre-7")
        self.rutas = Rutas(cuentas, Recuperaciones(lambda: 0), mensajes=None)

    def test_entra_con_su_contrasena(self):
        estado, cuerpo = self.rutas.entrar("eva@example.com", "caballo-torre-7")
        self.assertEqual(estado, 200)
        self.assertTrue(cuerpo["sesion"])

    def test_no_distingue_la_cuenta_de_la_contrasena(self):
        self.assertEqual(
            self.rutas.entrar("eva@example.com", "otra"), self.rutas.entrar("luis@example.com", "otra")
        )


if __name__ == "__main__":
    unittest.main()
