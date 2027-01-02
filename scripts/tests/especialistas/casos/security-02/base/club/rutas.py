class Rutas:
    def __init__(self, cuentas):
        self.cuentas = cuentas

    def entrar(self, correo, contrasena):
        sesion = self.cuentas.entrar(correo, contrasena)
        if sesion is None:
            return 401, {"error": "El correo o la contraseña no corresponden."}
        return 200, {"sesion": sesion}
