-- Unidad 3 · Práctica 3.3 · La tienda sigue vendiendo
-- Script para pgbench: registra un pedido nuevo (con su detalle) cada 200 ms.
-- Se usa con:
--   docker compose exec postgres pgbench -U estudiante -n -f /sql/3_3_insertar_pedidos.sql -c 1 -T 300 tienda
-- Para detenerlo antes de tiempo: Ctrl + C.
\set cliente random(1, 200000)
\set producto random(1, 88)
BEGIN;
INSERT INTO tienda.pedidos (id_pedido, id_cliente, fecha_pedido, estado, metodo_pago)
VALUES (nextval('tienda.seq_pedidos'), :cliente, DATE '2025-12-31', 'en_transito', 'pse');
\sleep 100 ms
INSERT INTO tienda.detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario)
SELECT currval('tienda.seq_pedidos'), id_producto, 1, precio_lista
FROM tienda.productos WHERE id_producto = :producto;
COMMIT;
\sleep 100 ms
