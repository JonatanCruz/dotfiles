from collections import Counter


class Cupo:
    """Cuántos préstamos lleva cada quien en el día."""

    def __init__(self, maximo, hoy):
        self._maximo = maximo
        self._hoy = hoy
        self._dia = None
        self._usados = Counter()

    def _usados_hoy(self):
        if self._dia != self._hoy():
            self._dia = self._hoy()
            self._usados.clear()
        return self._usados

    def queda(self, quien):
        return self._usados_hoy()[quien] < self._maximo

    def usar(self, quien):
        self._usados_hoy()[quien] += 1
