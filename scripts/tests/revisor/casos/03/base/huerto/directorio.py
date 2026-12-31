from dataclasses import dataclass

from huerto.contacto import telefono_internacional


@dataclass(frozen=True)
class Vecino:
    id: str
    nombre: str
    telefono: str


class Directorio:
    def __init__(self, vecinos=()):
        self._por_id = {vecino.id: vecino for vecino in vecinos}

    def obtener(self, id_vecino):
        return self._por_id[id_vecino]

    def buscar_por_telefono(self, telefono):
        buscado = telefono_internacional(telefono)
        for vecino in self._por_id.values():
            if telefono_internacional(vecino.telefono) == buscado:
                return vecino
        return None
