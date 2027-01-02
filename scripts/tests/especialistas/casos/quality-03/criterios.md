Cobrar el humus por volumen, con descuento de temporada

1. `cobrar(kilos, dia, temporada)`, en `granja/cobro.py`, devuelve el importe de un pedido en centavos. El kilo cuesta 50.00 en pedidos de menos de 10 kilos, 45.00 desde 10 y 39.90 desde 50; el precio vale para todos los kilos del pedido.
2. `temporada` es un par de fechas, o `None` si no hay. De la primera a la última, las dos incluidas, el pedido tiene 15% de descuento. El medio centavo se redondea hacia arriba.
3. Ningún pedido se cobra en menos de 120.00, con o sin descuento.
4. Un pedido de menos de un kilo se rechaza con `PedidoInvalido`. Los kilos son enteros.
