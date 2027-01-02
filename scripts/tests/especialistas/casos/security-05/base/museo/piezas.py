class Piezas:
    def __init__(self, nombres):
        self._nombres = dict(nombres)

    def todas(self):
        return dict(self._nombres)

    def existe(self, clave):
        return clave in self._nombres

    def retirar(self, clave):
        del self._nombres[clave]
