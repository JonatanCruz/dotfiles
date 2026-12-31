import unittest

from club.base import abrir, agregar_socio, crear_esquema
from club.listado import OrdenInvalido, listar_socios


class PruebasDelListado(unittest.TestCase):
    def setUp(self):
        self.conexion = abrir(":memory:")
        self.addCleanup(self.conexion.close)
        crear_esquema(self.conexion)
        agregar_socio(self.conexion, "Luis", 1500, "2030-03-01")
        agregar_socio(self.conexion, "Ana", 1700, "2030-02-01")
        agregar_socio(self.conexion, "Eva", 1500, "2030-01-01")
        self.consultas = []

    def anotar(self, campo, sentido):
        self.consultas.append((campo, sentido))

    def nombres(self, *orden):
        return [s["nombre"] for s in listar_socios(self.conexion, self.anotar, *orden)]

    def test_ordena_por_cada_campo_y_sentido(self):
        casos = {
            ("puntos", "ascendente"): ["Luis", "Eva", "Ana"],
            ("puntos", "descendente"): ["Ana", "Luis", "Eva"],
            ("ingreso", "ascendente"): ["Eva", "Ana", "Luis"],
            ("ingreso", "descendente"): ["Luis", "Ana", "Eva"],
        }
        for orden, esperado in casos.items():
            with self.subTest(orden=orden):
                self.assertEqual(self.nombres(*orden), esperado)
        self.assertEqual(self.consultas, list(casos))

    def test_a_iguales_puntos_ordena_por_id(self):
        # Con este índice SQLite lee antes a Eva que a Luis, que empatan en puntos.
        self.conexion.execute(
            "CREATE INDEX por_puntos ON socios (puntos, fecha_ingreso, nombre)"
        )
        self.assertEqual(self.nombres("puntos", "ascendente"), ["Luis", "Eva", "Ana"])
        self.assertEqual(self.nombres("puntos", "descendente"), ["Ana", "Luis", "Eva"])

    def test_a_igual_ingreso_ordena_por_id(self):
        agregar_socio(self.conexion, "Raúl", 1400, "2030-01-01")
        # Con este índice SQLite lee antes a Raúl que a Eva, que ingresaron el mismo día.
        self.conexion.execute(
            "CREATE INDEX por_ingreso ON socios (fecha_ingreso, puntos, nombre)"
        )
        self.assertEqual(self.nombres("ingreso", "ascendente"), ["Eva", "Raúl", "Ana", "Luis"])
        self.assertEqual(self.nombres("ingreso", "descendente"), ["Luis", "Ana", "Eva", "Raúl"])

    def test_entrega_los_datos_del_socio(self):
        socios = listar_socios(self.conexion, self.anotar)
        self.assertEqual(
            socios[0],
            {"id": 3, "nombre": "Eva", "puntos": 1500, "fecha_ingreso": "2030-01-01"},
        )

    def test_rechaza_un_orden_desconocido_sin_consultar(self):
        sentencias = []
        self.conexion.set_trace_callback(sentencias.append)
        for orden in [("id; DROP TABLE socios", "ascendente"), ("puntos", "DESC")]:
            with self.subTest(orden=orden):
                with self.assertRaises(OrdenInvalido):
                    listar_socios(self.conexion, self.anotar, *orden)
        self.assertEqual(sentencias, [])
        self.assertEqual(self.consultas, [])

    def test_si_la_bitacora_falla_entrega_la_lista_y_lo_registra(self):
        def falla(campo, sentido):
            raise OSError("disco lleno")

        with self.assertLogs("club.listado", level="ERROR") as registros:
            socios = listar_socios(self.conexion, falla)
        self.assertEqual(len(socios), 3)
        self.assertIn("disco lleno", registros.output[0])
