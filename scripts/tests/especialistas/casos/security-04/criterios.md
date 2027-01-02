Importar los precios de un proveedor

1. `importarPrecios(direccion)` trae la lista de precios de una dirección que escribe quien administra la tienda y devuelve `[{ producto, centavos }]`.
2. Sólo se piden direcciones `https` de los proveedores de `config/proveedores.json`; cualquier otra se rechaza con `DireccionNoPermitida` sin mandarle nada.
3. Si el proveedor no responde en 10 segundos, responde con un error, o manda más de 1 MB o algo que no es una lista de precios, se lanza `ImportacionFallida` y el motivo queda en la bitácora.
