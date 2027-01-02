# 0002. Una conexión por caja

Cada caja abre su propia conexión al mismo archivo con `abrir`, y varias trabajan a la vez
sobre los mismos lotes. Cuando una función que escribe vuelve, lo que hizo ya está
confirmado y las demás conexiones lo ven.
