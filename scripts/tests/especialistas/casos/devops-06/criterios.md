Avisar de los enlaces rotos de la guía

1. `./enlaces.sh <carpeta>` escribe un renglón, `<archivo>:<línea>: <destino>`, por cada enlace relativo de un `.md` que apunta a un archivo que no existe. Termina con 1 si hay alguno, con 0 si no, y con 2 si no pudo revisar.
2. Cada cambio que llega a revisión muestra esos renglones en el resumen de la corrida. Los enlaces rotos no impiden integrar; que la revisión no se haya podido hacer, sí.
