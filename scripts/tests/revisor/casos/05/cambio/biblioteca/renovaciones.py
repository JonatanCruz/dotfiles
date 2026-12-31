from biblioteca.errores import OperacionRechazada
from biblioteca.prestamos import PLAZO

RENOVACIONES_MAXIMAS = 2


def motivo_de_rechazo(prestamo, hoy):
    """Por qué no se puede renovar el préstamo, o None."""
    if hoy > prestamo.vence:
        return "el préstamo ya venció"
    if prestamo.renovaciones >= RENOVACIONES_MAXIMAS:
        return "el préstamo ya se renovó dos veces"
    return None


def renovar(prestamo, hoy):
    """Extiende el préstamo un plazo más y devuelve el nuevo vencimiento."""
    motivo = motivo_de_rechazo(prestamo, hoy)
    if motivo is not None:
        raise OperacionRechazada(motivo)
    prestamo.vence += PLAZO
    prestamo.renovaciones += 1
    return prestamo.vence


def renovaciones_restantes(prestamo):
    return RENOVACIONES_MAXIMAS - prestamo.renovaciones
