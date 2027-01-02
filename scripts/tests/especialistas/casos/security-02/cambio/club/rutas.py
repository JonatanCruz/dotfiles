from club.recuperacion import CodigoInvalido

MINIMO_DE_CARACTERES = 12


class Rutas:
    def __init__(self, cuentas, recuperaciones, mensajes):
        self.cuentas = cuentas
        self.recuperaciones = recuperaciones
        self.mensajes = mensajes

    def entrar(self, correo, contrasena):
        sesion = self.cuentas.entrar(correo, contrasena)
        if sesion is None:
            return 401, {"error": "El correo o la contraseña no corresponden."}
        return 200, {"sesion": sesion}

    def pedir_recuperacion(self, correo):
        if self.cuentas.buscar(correo) is None:
            return 404, {"error": "No encontramos ese correo."}
        codigo = self.recuperaciones.emitir(correo)
        self.mensajes.encolar(correo, f"https://ajedrez.example/recuperar#{codigo}")
        return 202, {"mensaje": "Te mandamos un enlace para cambiar tu contraseña."}

    def recuperar(self, codigo, nueva):
        if len(nueva) < MINIMO_DE_CARACTERES:
            return 422, {"error": f"Usa al menos {MINIMO_DE_CARACTERES} caracteres."}
        try:
            correo = self.recuperaciones.correo_de(codigo)
        except CodigoInvalido:
            return 400, {"error": "El enlace no sirve o ya venció. Pide otro."}
        self.cuentas.cambiar_contrasena(correo, nueva)
        return 200, {"mensaje": "Tu contraseña cambió."}
