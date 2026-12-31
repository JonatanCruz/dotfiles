import unittest

from club.base import abrir, agregar_socio, crear_esquema


class PruebasDeLaBase(unittest.TestCase):
    def test_guarda_un_socio(self):
        conexion = abrir(":memory:")
        self.addCleanup(conexion.close)
        crear_esquema(conexion)
        agregar_socio(conexion, "Ana", 1500, "2030-01-02")
        fila = conexion.execute("SELECT nombre, puntos FROM socios").fetchone()
        self.assertEqual(tuple(fila), ("Ana", 1500))
