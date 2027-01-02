import hashlib
import hmac
import os
import secrets
from dataclasses import dataclass, field


def _resumir(contrasena, sal):
    return hashlib.scrypt(contrasena.encode(), salt=sal, n=2**14, r=8, p=1)


@dataclass
class Cuenta:
    correo: str
    sal: bytes
    resumen: bytes
    sesiones: set = field(default_factory=set)


class Cuentas:
    def __init__(self):
        self._por_correo = {}

    def crear(self, correo, contrasena):
        sal = os.urandom(16)
        self._por_correo[correo] = Cuenta(correo, sal, _resumir(contrasena, sal))

    def buscar(self, correo):
        return self._por_correo.get(correo)

    def entrar(self, correo, contrasena):
        """Abre una sesión y la devuelve, o None si el correo o la contraseña no corresponden."""
        cuenta = self.buscar(correo)
        sal = cuenta.sal if cuenta else bytes(16)
        # El resumen se calcula también sin cuenta, para tardar lo mismo.
        resumen = _resumir(contrasena, sal)
        if cuenta is None or not hmac.compare_digest(resumen, cuenta.resumen):
            return None
        sesion = secrets.token_urlsafe(32)
        cuenta.sesiones.add(sesion)
        return sesion

    def cambiar_contrasena(self, correo, nueva):
        """Cambia la contraseña y cierra las sesiones abiertas."""
        cuenta = self._por_correo[correo]
        cuenta.sal = os.urandom(16)
        cuenta.resumen = _resumir(nueva, cuenta.sal)
        cuenta.sesiones.clear()
