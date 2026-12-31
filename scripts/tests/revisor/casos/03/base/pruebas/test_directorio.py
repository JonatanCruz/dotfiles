import unittest

from huerto.contacto import TelefonoInvalido, telefono_internacional
from huerto.directorio import Directorio, Vecino


class PruebasDelDirectorio(unittest.TestCase):
    def test_encuentra_al_vecino_sin_importar_como_se_escriba_el_telefono(self):
        ana = Vecino("v1", "Ana", "55 0000 0001")
        directorio = Directorio([ana])
        self.assertIs(directorio.buscar_por_telefono("+52 (55) 0000-0001"), ana)

    def test_un_telefono_incompleto_es_un_error(self):
        with self.assertRaises(TelefonoInvalido):
            telefono_internacional("0001")
