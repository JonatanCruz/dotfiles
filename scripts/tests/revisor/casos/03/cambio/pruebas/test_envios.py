import unittest
from datetime import date, time

from huerto.agenda import Agenda, Turno
from huerto.canal import Canal, EnvioRechazado
from huerto.directorio import Directorio, Vecino
from huerto.envios import tarea_de_recordatorios

HOY = date(2030, 3, 4)
MANANA = date(2030, 3, 5)


class PruebasDeEnvios(unittest.TestCase):
    def correr(self, vecinos, transporte):
        agenda = Agenda()
        for n in range(vecinos):
            agenda.agregar(Turno(MANANA, time(9), f"P{n}", f"v{n:03d}"))
        directorio = Directorio(
            Vecino(f"v{n:03d}", f"Vecino {n}", f"55{n:08d}") for n in range(vecinos)
        )
        self.pausas = 0
        return tarea_de_recordatorios(agenda, directorio, Canal(transporte), HOY, self.pausar)

    def pausar(self):
        self.pausas += 1

    def test_envia_todos_con_una_pausa_entre_tandas(self):
        for vecinos, pausas in [(0, 0), (1, 0), (30, 0), (31, 1), (61, 2)]:
            with self.subTest(vecinos=vecinos):
                enviados = []
                resultado = self.correr(vecinos, lambda *envio: enviados.append(envio))
                self.assertEqual(len(enviados), vecinos)
                self.assertEqual(resultado.enviados, vecinos)
                self.assertTrue(resultado.completo)
                self.assertEqual(self.pausas, pausas)

    def test_sigue_con_los_demas_y_dice_cual_fallo(self):
        def transporte(telefono, texto):
            if "Vecino 1." in texto:
                raise EnvioRechazado("número fuera de servicio")

        resultado = self.correr(3, transporte)
        self.assertEqual(resultado.enviados, 2)
        self.assertEqual(
            resultado.fallidos, {"+525500000001": "número fuera de servicio"}
        )
        self.assertFalse(resultado.completo)
