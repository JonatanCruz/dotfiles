class Servicio:
    def __init__(self, piezas):
        self.piezas = piezas

    def atender(self, peticion):
        if (peticion.metodo, peticion.ruta) == ("GET", "/piezas"):
            if peticion.puesto not in ("guia", "restaurador", "curador"):
                return 403, {"error": "Tu puesto no permite esto."}
            return 200, self.piezas.todas()
        return 404, {"error": "No existe."}
