import unittest

from apiario.cobro import PedidoInvalido
from apiario.pedidos import Pedido, Renglon
from apiario.recibo import recibo


class PruebasDeRecibo(unittest.TestCase):
    def test_con_descuento(self):
        pedido = Pedido("ana", (Renglon("azahar", 10, 12000), Renglon("mezquite", 2, 9950)))
        self.assertEqual(
            recibo(pedido),
            "Cliente: ana\n"
            "\n"
            "10 x azahar   $1,200.00\n"
            "2 x mezquite    $199.00\n"
            "Descuento      -$139.90\n"
            "Total         $1,259.10\n",
        )

    def test_sin_descuento_no_lo_menciona(self):
        self.assertEqual(
            recibo(Pedido("ana", (Renglon("azahar", 1, 12000),))),
            "Cliente: ana\n\n1 x azahar  $120.00\nTotal       $120.00\n",
        )

    def test_un_pedido_invalido_no_tiene_recibo(self):
        with self.assertRaises(PedidoInvalido):
            recibo(Pedido("ana", ()))
