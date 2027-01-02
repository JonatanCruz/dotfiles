from dataclasses import dataclass, field


@dataclass(frozen=True)
class Peticion:
    metodo: str
    ruta: str
    origen: str
    persona: str
    puesto: str
    datos: dict = field(default_factory=dict)
