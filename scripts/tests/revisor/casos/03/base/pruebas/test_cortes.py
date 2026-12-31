import unittest
from datetime import date

from huerto.canal import Canal
from huerto.contacto import TelefonoInvalido
from huerto.cortes import avisar_corte
from huerto.directorio import Directorio, Vecino


class PruebasDeCortes(unittest.TestCase):
    def test_avisa_a_todos_los_vecinos(self):
        enviados = []
        canal = Canal(lambda *envio: enviados.append(envio))
        directorio = Directorio([Vecino("v1", "Ana", "55 0000 0001")])
        avisar_corte(directorio, canal, date(2030, 3, 5), pausar=lambda: None)
        self.assertEqual(
            enviados, [("+525500000001", "El 05/03 no habrá agua en el huerto.")]
        )

    def test_el_directorio_no_acepta_un_telefono_incompleto(self):
        with self.assertRaises(TelefonoInvalido):
            Directorio([Vecino("v1", "Ana", "0001")])

    def test_el_directorio_no_acepta_un_telefono_repetido(self):
        with self.assertRaises(ValueError):
            Directorio(
                [Vecino("v1", "Ana", "55 0000 0001"), Vecino("v2", "Luis", "5500000001")]
            )
