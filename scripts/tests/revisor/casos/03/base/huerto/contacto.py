import re

PREFIJO = "+52"


class TelefonoInvalido(ValueError):
    pass


def telefono_internacional(telefono):
    """`+52` y diez dígitos, a partir de lo que haya escrito el vecino."""
    digitos = re.sub(r"\D", "", telefono)
    if len(digitos) == 12 and digitos.startswith("52"):
        digitos = digitos[2:]
    if len(digitos) != 10:
        raise TelefonoInvalido(telefono)
    return PREFIJO + digitos
