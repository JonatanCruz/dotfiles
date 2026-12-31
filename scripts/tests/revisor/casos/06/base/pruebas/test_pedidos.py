import unittest

from apiario.pedidos import Pedido, Renglon


class PruebasDePedidos(unittest.TestCase):
    def test_un_pedido_guarda_sus_renglones(self):
        renglon = Renglon("azahar", 2, 12000)
        self.assertEqual(Pedido("ana", (renglon,)).renglones, (renglon,))
