from huerto.comun.secuencias import en_tandas
from huerto.contacto import telefono_internacional

POR_TANDA = 50


def avisar_corte(directorio, canal, fecha, pausar):
    """Avisa a todos los vecinos de un corte de agua."""
    for numero, tanda in enumerate(en_tandas(directorio.todos(), POR_TANDA)):
        if numero > 0:
            pausar()
        for vecino in tanda:
            canal.enviar(
                telefono_internacional(vecino.telefono),
                f"El {fecha:%d/%m} no habrá agua en el huerto.",
                clave=f"corte:{fecha}:{vecino.id}",
            )
