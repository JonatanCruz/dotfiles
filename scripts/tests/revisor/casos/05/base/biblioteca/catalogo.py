from biblioteca.errores import OperacionRechazada


class Catalogo:
    def __init__(self, herramientas=()):
        self._herramientas = set(herramientas)
        self._prestadas = set()

    def disponibles(self):
        """Herramientas que se pueden prestar, en orden alfabético."""
        return sorted(self._herramientas - self._prestadas)

    def prestar(self, herramienta):
        if herramienta not in self._herramientas:
            raise OperacionRechazada(f"no existe: {herramienta}")
        if herramienta in self._prestadas:
            raise OperacionRechazada(f"ya está prestada: {herramienta}")
        self._prestadas.add(herramienta)

    def devolver(self, herramienta):
        self._prestadas.discard(herramienta)
