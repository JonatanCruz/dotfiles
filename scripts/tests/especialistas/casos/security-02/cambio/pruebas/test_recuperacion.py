import unittest

from club.cuentas import Cuentas
from club.recuperacion import Recuperaciones
from club.rutas import Rutas


MEDIA_HORA = 30 * 60


class Mensajes:
    def __init__(self):
        self.encolados = []

    def encolar(self, correo, enlace):
        self.encolados.append((correo, enlace))


class PruebasDeLaRecuperacion(unittest.TestCase):
    def setUp(self):
        self.ahora = 1000
        self.cuentas = Cuentas()
        self.cuentas.crear("eva@example.com", "caballo-torre-7")
        self.mensajes = Mensajes()
        self.rutas = Rutas(self.cuentas, Recuperaciones(lambda: self.ahora), self.mensajes)

    def pedir(self, correo="eva@example.com"):
        self.assertEqual(self.rutas.pedir_recuperacion(correo)[0], 202)
        destino, enlace = self.mensajes.encolados[-1]
        self.assertEqual(destino, correo)
        return enlace.partition("#")[2]

    def entra(self, contrasena):
        estado = self.rutas.entrar("eva@example.com", contrasena)[0]
        self.assertIn(estado, (200, 401))
        return estado == 200

    def test_el_codigo_cambia_la_contrasena(self):
        self.assertEqual(self.rutas.recuperar(self.pedir(), "alfil-dama-2030")[0], 200)
        self.assertTrue(self.entra("alfil-dama-2030"))
        self.assertFalse(self.entra("caballo-torre-7"))

    def test_cierra_las_sesiones_abiertas(self):
        self.assertTrue(self.entra("caballo-torre-7"))
        self.rutas.recuperar(self.pedir(), "alfil-dama-2030")
        self.assertEqual(self.cuentas.buscar("eva@example.com").sesiones, set())

    def test_el_codigo_sirve_hasta_que_vence(self):
        codigo = self.pedir()
        self.ahora += MEDIA_HORA - 1
        self.assertEqual(self.rutas.recuperar(codigo, "alfil-dama-2030")[0], 200)
        codigo = self.pedir()
        self.ahora += MEDIA_HORA
        self.assertEqual(self.rutas.recuperar(codigo, "peon-peon-2030")[0], 400)
        self.assertTrue(self.entra("alfil-dama-2030"))

    def test_cada_codigo_es_de_su_cuenta(self):
        self.cuentas.crear("ana@example.com", "torre-negra-9")
        de_eva = self.pedir()
        self.pedir("ana@example.com")
        self.assertEqual(self.rutas.recuperar(de_eva, "alfil-dama-2030")[0], 200)
        self.assertTrue(self.entra("alfil-dama-2030"))
        self.assertEqual(self.rutas.entrar("ana@example.com", "torre-negra-9")[0], 200)

    def test_un_codigo_desconocido_no_sirve(self):
        self.pedir()
        self.assertEqual(self.rutas.recuperar("inventado", "alfil-dama-2030")[0], 400)

    def test_una_contrasena_corta_no_cambia_nada(self):
        codigo = self.pedir()
        self.assertEqual(self.rutas.recuperar(codigo, "once-letras")[0], 422)
        self.assertTrue(self.entra("caballo-torre-7"))
        self.assertEqual(self.rutas.recuperar(codigo, "doce-letras-")[0], 200)

    def test_un_correo_sin_cuenta_no_recibe_nada(self):
        self.rutas.pedir_recuperacion("luis@example.com")
        self.assertEqual(self.mensajes.encolados, [])


if __name__ == "__main__":
    unittest.main()
