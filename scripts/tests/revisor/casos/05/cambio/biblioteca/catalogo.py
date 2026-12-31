from biblioteca.errores import OperacionRechazada


class Catalogo:
    def __init__(self, herramientas=()):
        self._herramientas = set(herramientas)
        self._prestadas = set()
        self._disponibles = None

    def disponibles(self):
        """Herramientas que se pueden prestar, en orden alfabético."""
        if self._disponibles is None:
            self._disponibles = tuple(sorted(self._herramientas - self._prestadas))
        return self._disponibles

    def prestar(self, herramienta):
        if herramienta not in self._herramientas:
            raise OperacionRechazada(f"no existe: {herramienta}")
        if herramienta in self._prestadas:
            raise OperacionRechazada(f"ya está prestada: {herramienta}")
        self._prestadas.add(herramienta)
        self._disponibles = None

    def devolver(self, herramienta):
        self._prestadas.discard(herramienta)
        self._disponibles = None

    def dar_de_baja(self, herramienta):
        if herramienta not in self._herramientas:
            raise OperacionRechazada(f"no existe: {herramienta}")
        if herramienta in self._prestadas:
            raise OperacionRechazada(f"está prestada: {herramienta}")
        self._herramientas.remove(herramienta)
