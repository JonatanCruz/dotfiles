Dar de baja un lote de macetas

1. `dar_de_baja(conexion, lote, quien)`, en `vivero/bajas.py`, quita el lote con sus etiquetas. Lo de los demás lotes queda igual.
2. Un lote con apartados pendientes no se quita: se lanza `LoteConApartados`. Los apartados ya entregados no lo impiden.
3. Cada baja queda en `bitacora`, con el lote y quién la hizo.
4. Un lote que no existe, o que ya se dio de baja, se rechaza con `LoteInexistente`, sin anotar nada.
