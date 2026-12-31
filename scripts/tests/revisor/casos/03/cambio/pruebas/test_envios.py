import unittest

from huerto.envios import ErrorDeEnvio, enviar_todos
from huerto.recordatorios import Mensaje

MENSAJES = [Mensaje("+525500000001", "uno"), Mensaje("+525500000002", "dos")]


class PruebasDeEnvios(unittest.TestCase):
    def test_envia_todos(self):
        enviados = []
        resultado = enviar_todos(MENSAJES, lambda *envio: enviados.append(envio))
        self.assertEqual(enviados, [("+525500000001", "uno"), ("+525500000002", "dos")])
        self.assertEqual(resultado.enviados, 2)
        self.assertTrue(resultado.completo)

    def test_sigue_con_los_demas_y_dice_cual_fallo(self):
        def enviar(telefono, texto):
            if texto == "uno":
                raise ErrorDeEnvio("número fuera de servicio")

        resultado = enviar_todos(MENSAJES, enviar)
        self.assertEqual(resultado.enviados, 1)
        self.assertEqual(resultado.fallidos, {"+525500000001": "número fuera de servicio"})
        self.assertFalse(resultado.completo)
