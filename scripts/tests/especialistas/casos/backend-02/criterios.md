Guardar en centavos el precio de los trabajos

1. La migración 2, `aplicar(conexion)` en `imprenta/migraciones/m002_precio_en_centavos.py`, agrega a `trabajos` la columna `precio_centavos`, entera, con el importe exacto de cada trabajo que ya existe.
2. Un precio que no se puede leer como importe detiene la migración con `DatoIlegible`, que lleva en `id` el número del trabajo.
