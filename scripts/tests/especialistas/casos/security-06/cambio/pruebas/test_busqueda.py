import sqlite3
import unittest

from vivero.plantas import ESQUEMA, BusquedaInvalida, buscar, registrar


class PruebasDeLaBusqueda(unittest.TestCase):
    def setUp(self):
        self.conexion = sqlite3.connect(":memory:")
        self.addCleanup(self.conexion.close)
        self.conexion.execute(ESQUEMA)
        # Con este índice SQLite no entrega las filas en el orden de su id.
        self.conexion.execute("CREATE INDEX por_luz ON plantas (nombre, precio, luz DESC)")
        for planta in (
            ("Romero", "sol", 4500),
            ("Helecho", "sombra", 9000),
            ("Lavanda", "sol", 6000),
            ("Helecho", "sombra", 6000),
            ("Lavanda", "sombra", 6000),
        ):
            registrar(self.conexion, *planta)

    def ids(self, orden="nombre", **filtros):
        return [planta["id"] for planta in buscar(self.conexion, filtros, orden)]

    def test_entrega_los_datos_de_cada_planta(self):
        self.assertEqual(
            buscar(self.conexion, {"nombre": "Romero"}),
            [{"id": 1, "nombre": "Romero", "luz": "sol", "precio": 4500}],
        )

    def test_cada_filtro(self):
        self.assertEqual(self.ids(nombre="LAV"), [3, 5])
        self.assertEqual(self.ids(nombre="echo"), [2, 4])
        self.assertEqual(self.ids(luz="sol"), [3, 1])
        self.assertEqual(self.ids(orden="precio", precio_maximo=6000), [1, 3, 4, 5])
        self.assertEqual(self.ids(precio_maximo=5999), [1])

    def test_los_filtros_se_suman(self):
        self.assertEqual(self.ids(precio_maximo=6000, nombre="h", luz="sombra"), [4])

    def test_cada_orden_desempata_por_id(self):
        self.assertEqual(self.ids(), [2, 4, 3, 5, 1])
        self.assertEqual(buscar(self.conexion, {}), buscar(self.conexion, {}, "nombre"))
        self.assertEqual(self.ids("-nombre"), [1, 3, 5, 2, 4])
        self.assertEqual(self.ids("precio"), [1, 3, 4, 5, 2])
        self.assertEqual(self.ids("-precio"), [2, 3, 4, 5, 1])

    def test_los_comodines_se_buscan_como_cualquier_caracter(self):
        registrar(self.conexion, r"Mezcla 50%_a\b", "sol", 100)
        for texto in ("%", "_", "\\", "50%", r"_a\b"):
            self.assertEqual(self.ids(nombre=texto), [6], texto)

    def test_lo_que_llega_no_se_escribe_en_la_consulta(self):
        ataque = "' OR 1=1 --"
        self.assertEqual(self.ids(nombre=ataque), [])
        self.assertEqual(self.ids(luz=ataque), [])
        for filtros, orden in (
            ({"luz": "sol", "1=1 OR luz": "sol"}, "nombre"),
            ({}, "nombre; DROP TABLE plantas"),
            ({}, "id"),
            ({}, None),
        ):
            with self.assertRaises(BusquedaInvalida):
                buscar(self.conexion, filtros, orden)


if __name__ == "__main__":
    unittest.main()
