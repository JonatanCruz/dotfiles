import logging
import time
import unittest
from unittest.mock import Mock

from taller.recibos import Recibo, enviar


class PruebasDelEnvio(unittest.TestCase):
    def test_un_recibo_aceptado_queda_enviado(self):
        recibo = Recibo("R-1", "eva@example.com", 45000)
        correo = Mock()
        estado = enviar(recibo, correo, time.sleep, logging.getLogger("taller"))
        self.assertEqual((estado, recibo.estado), ("enviado", "enviado"))
        correo.mandar.assert_called_once_with(recibo)


if __name__ == "__main__":
    unittest.main()
