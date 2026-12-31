import unittest

from apiario.cobro import Cobro, PedidoInvalido, cobrar
from apiario.pedidos import Pedido, Renglon


def pedido(*renglones):
    return Pedido("ana", tuple(Renglon(*renglon) for renglon in renglones))


class PruebasDeCobro(unittest.TestCase):
    def test_suma_los_renglones(self):
        cobro = cobrar(pedido(("azahar", 2, 12000), ("mezquite", 1, 9950)))
        self.assertEqual(cobro, Cobro(importe=33950, descuento=0))
        self.assertEqual(cobro.total, 33950)

    def test_descuento_segun_los_frascos_del_pedido(self):
        casos = [(11, 0), (12, 1200), (47, 4700), (48, 9600), (49, 9800)]
        for frascos, descuento in casos:
            with self.subTest(frascos=frascos):
                cobro = cobrar(pedido(("azahar", frascos, 1000)))
                self.assertEqual(cobro, Cobro(frascos * 1000, descuento))

    def test_cuenta_los_frascos_de_todos_los_renglones(self):
        cobro = cobrar(pedido(("azahar", 6, 1000), ("mezquite", 6, 1000)))
        self.assertEqual(cobro, Cobro(importe=12000, descuento=1200))
        self.assertEqual(cobro.total, 10800)

    def test_redondea_el_descuento_hacia_abajo(self):
        self.assertEqual(cobrar(pedido(("azahar", 13, 333))), Cobro(4329, 432))

    def test_rechaza_un_pedido_sin_renglones(self):
        with self.assertRaises(PedidoInvalido):
            cobrar(pedido())

    def test_rechaza_una_cantidad_que_no_es_un_entero_positivo(self):
        for cantidad in (0, -1, 1.5, "2", True, None):
            with self.subTest(cantidad=cantidad):
                with self.assertRaises(PedidoInvalido):
                    cobrar(pedido(("azahar", 1, 1000), ("mezquite", cantidad, 1000)))
