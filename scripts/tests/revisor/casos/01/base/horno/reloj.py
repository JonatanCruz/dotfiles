from datetime import timedelta, timezone

ZONA_DEL_TALLER = timezone(timedelta(hours=-6))


def hora_del_taller(momento):
    return momento.astimezone(ZONA_DEL_TALLER)
