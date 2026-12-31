from dataclasses import dataclass


@dataclass(frozen=True)
class Renglon:
    miel: str
    cantidad: int
    precio: int


@dataclass(frozen=True)
class Pedido:
    cliente: str
    renglones: tuple
