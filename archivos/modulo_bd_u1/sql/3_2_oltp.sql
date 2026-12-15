-- Unidad 3 · Práctica 3.2 · Lo que hace la tienda mientras tanto
-- Cada "transacción" de pgbench imita a un cliente que abre la página
-- de uno de sus pedidos: busca el pedido y sus productos por llave primaria.
-- Se usa con:
--   docker compose exec postgres pgbench -U estudiante -d tienda -n -f /sql/3_2_oltp.sql -c 4 -T 60 -P 5
\set id random(1, 2000000)
SELECT * FROM tienda.pedidos        WHERE id_pedido = :id;
SELECT * FROM tienda.detalle_pedido WHERE id_pedido = :id;
