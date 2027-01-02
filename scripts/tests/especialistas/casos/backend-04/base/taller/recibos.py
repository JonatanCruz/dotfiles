from dataclasses import dataclass


@dataclass
class Recibo:
    folio: str
    direccion: str
    importe_centavos: int
    estado: str = "pendiente"


def enviar(recibo, correo, dormir, bitacora):
    correo.mandar(recibo)
    recibo.estado = "enviado"
    return recibo.estado
