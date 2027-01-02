from importlib import import_module
from pkgutil import iter_modules


def migrar(conexion):
    """Corre todas las migraciones, en el orden de su número."""
    for modulo in sorted(iter_modules(__path__), key=lambda modulo: modulo.name):
        import_module(f"{__name__}.{modulo.name}").aplicar(conexion)
