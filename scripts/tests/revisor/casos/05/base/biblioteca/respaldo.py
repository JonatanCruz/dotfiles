import csv
from datetime import date

from biblioteca.prestamos import Prestamo

COLUMNAS = ["herramienta", "vecino", "vence"]


def guardar(prestamos, archivo):
    escritor = csv.writer(archivo)
    escritor.writerow(COLUMNAS)
    for prestamo in prestamos:
        escritor.writerow([prestamo.herramienta, prestamo.vecino, prestamo.vence.isoformat()])


def leer(archivo):
    return [
        Prestamo(fila["herramienta"], fila["vecino"], date.fromisoformat(fila["vence"]))
        for fila in csv.DictReader(archivo)
    ]
