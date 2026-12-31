from dataclasses import dataclass

from huerto.contacto import telefono_internacional


@dataclass(frozen=True)
class Vecino:
    id: str
    nombre: str
    telefono: str


class Directorio:
    def __init__(self, vecinos=()):
        self._por_id = {}
        for vecino in vecinos:
            telefono_internacional(vecino.telefono)
            self._por_id[vecino.id] = vecino

    def obtener(self, id_vecino):
        return self._por_id[id_vecino]

    def todos(self):
        return list(self._por_id.values())
