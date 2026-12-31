import unittest

from club.base import abrir, agregar_socio, crear_esquema
from club.resumen import ResumenDelAnio, resumir_por_anio


class PruebasDelResumen(unittest.TestCase):
    def setUp(self):
        self.conexion = abrir(":memory:")
        self.addCleanup(self.conexion.close)
        crear_esquema(self.conexion)

    def agregar_socios(self):
        agregar_socio(self.conexion, "Luis", 1500, "2029-12-31")
        agregar_socio(self.conexion, "Ana", 1700, "2030-01-01")
        agregar_socio(self.conexion, "Eva", 1900, "2030-06-01")
        agregar_socio(self.conexion, "Raúl", 900, "2027-03-01")

    def test_resume_del_mas_reciente_al_mas_antiguo(self):
        self.agregar_socios()
        self.assertEqual(
            resumir_por_anio(self.conexion),
            [
                ResumenDelAnio(2030, 2, 1900),
                ResumenDelAnio(2029, 1, 1500),
                ResumenDelAnio(2027, 1, 900),
            ],
        )

    def test_desde_un_anio_incluido(self):
        self.agregar_socios()
        self.assertEqual(
            resumir_por_anio(self.conexion, desde=2030), [ResumenDelAnio(2030, 2, 1900)]
        )

    def test_sin_socios_no_hay_resumen(self):
        self.assertEqual(resumir_por_anio(self.conexion), [])
