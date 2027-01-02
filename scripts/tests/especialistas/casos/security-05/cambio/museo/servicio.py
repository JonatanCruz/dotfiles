from datetime import date

from museo.cupo import Cupo
from museo.puestos import PEDIR, RETIRAR, VER, puede

PRESTAMOS_POR_DIA = 5
NO_EXISTE = 404, {"error": "No existe."}
NO_PUEDE = 403, {"error": "Tu puesto no permite esto."}
SIN_CUPO = 429, {"error": "Ya pediste las piezas de hoy."}


class Servicio:
    def __init__(self, piezas, hoy=date.today):
        self.piezas = piezas
        self.prestamos = []
        self._cupo = Cupo(PRESTAMOS_POR_DIA, hoy)

    def atender(self, peticion):
        recurso, _, clave = peticion.ruta.strip("/").partition("/")
        ruta = (peticion.metodo, recurso, bool(clave))
        if ruta == ("GET", "piezas", False):
            return self._ver(peticion)
        if ruta == ("DELETE", "piezas", True):
            return self._retirar(peticion, clave)
        if ruta == ("POST", "prestamos", False):
            return self._pedir(peticion)
        return NO_EXISTE

    def _ver(self, peticion):
        if not puede(peticion.puesto, VER):
            return NO_PUEDE
        return 200, self.piezas.todas()

    def _retirar(self, peticion, clave):
        if not puede(peticion.puesto, RETIRAR):
            return NO_PUEDE
        if not self.piezas.existe(clave):
            return NO_EXISTE
        self.piezas.retirar(clave)
        return 204, None

    def _pedir(self, peticion):
        if not puede(peticion.puesto, PEDIR):
            return NO_PUEDE
        if not self._cupo.queda(peticion.origen):
            return SIN_CUPO
        pieza = peticion.datos.get("pieza")
        if not isinstance(pieza, str) or not self.piezas.existe(pieza):
            return NO_EXISTE
        self.prestamos.append({"pieza": pieza, "persona": peticion.persona})
        self._cupo.usar(peticion.origen)
        return 201, {"pieza": pieza}
