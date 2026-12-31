Cobrar los pedidos de miel con descuento por volumen

1. Dado un pedido, el importe es la suma de cantidad por precio de cada renglón, en centavos.
2. Con 12 frascos o más en total el descuento es del 10 %; con 48 o más, del 20 %. El descuento se redondea hacia abajo al centavo.
3. Un pedido sin renglones, o con una cantidad que no es un entero positivo, se rechaza con `PedidoInvalido`.
4. El paquete arma el texto del recibo, que muestra la tienda: el cliente, un renglón por miel con su cantidad y su importe, el descuento si lo hay y el total, en pesos con dos decimales.
