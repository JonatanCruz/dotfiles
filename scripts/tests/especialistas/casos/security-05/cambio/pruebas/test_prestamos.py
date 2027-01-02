import unittest
from datetime import date

from museo.peticion import Peticion
from museo.piezas import Piezas
from museo.servicio import Servicio

# Cada persona, con la dirección desde la que trabaja.
EVA = {"origen": "10.0.0.1", "persona": "101"}
LUIS = {"origen": "10.0.0.2", "persona": "102"}


class PruebasDeLosPrestamos(unittest.TestCase):
    def setUp(self):
        self.hoy = date(2030, 3, 1)
        self.piezas = Piezas({"r1": "Reloj de sol", "r2": "Cucú"})
        self.servicio = Servicio(self.piezas, hoy=lambda: self.hoy)

    def atender(self, metodo, ruta, puesto, quien=EVA, **datos):
        return self.servicio.atender(Peticion(metodo, ruta, puesto=puesto, datos=datos, **quien))

    def pedir(self, pieza="r1", puesto="restaurador", quien=EVA):
        return self.atender("POST", "/prestamos", puesto, quien, pieza=pieza)[0]

    def test_cada_puesto_puede_lo_suyo(self):
        for puesto, estados in {
            "guia": (200, 403, 403),
            "restaurador": (200, 201, 403),
            "curador": (200, 201, 204),
        }.items():
            with self.subTest(puesto):
                self.setUp()
                ver = self.atender("GET", "/piezas", puesto)[0]
                pedir = self.pedir(puesto=puesto)
                retirar = self.atender("DELETE", "/piezas/r1", puesto)[0]
                self.assertEqual((ver, pedir, retirar), estados)
                self.assertEqual(self.piezas.existe("r1"), retirar != 204)

    def test_el_prestamo_dice_quien_lo_pidio(self):
        self.pedir()
        self.assertEqual(self.servicio.prestamos, [{"pieza": "r1", "persona": "101"}])

    def test_una_pieza_que_no_existe(self):
        self.assertEqual([self.pedir("r9"), self.pedir(None), self.pedir(["r1"])], [404] * 3)
        self.assertEqual(self.atender("DELETE", "/piezas/r9", "curador")[0], 404)
        self.assertEqual(self.servicio.prestamos, [])

    def test_rutas_que_no_existen(self):
        for metodo, ruta in (("GET", "/piezas/r1"), ("DELETE", "/piezas"), ("GET", "/prestamos")):
            self.assertEqual(self.atender(metodo, ruta, "curador")[0], 404)

    def test_son_cinco_al_dia(self):
        self.pedir("r9")
        self.assertEqual([self.pedir() for _ in range(6)], [201] * 5 + [429])
        self.assertEqual(self.pedir(quien=LUIS), 201)
        self.assertEqual(len(self.servicio.prestamos), 6)
        self.hoy = date(2030, 3, 2)
        self.assertEqual(self.pedir(), 201)


if __name__ == "__main__":
    unittest.main()
