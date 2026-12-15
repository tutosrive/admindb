-- =====================================================================
-- Unidad 3 · Deja los datos como recién generados (sin tocar sus índices)
-- Borra los pedidos creados en las prácticas 3.2 y 3.3 y restablece el
-- inventario. Ejecutar:
--   docker compose exec postgres psql -U estudiante -d tienda -f /sql/99_restaurar.sql
-- =====================================================================
DELETE FROM tienda.detalle_pedido WHERE id_pedido > 2000000;
DELETE FROM tienda.pedidos        WHERE id_pedido > 2000000;
ALTER SEQUENCE tienda.seq_pedidos RESTART WITH 2000001;
UPDATE tienda.inventario SET existencias = 100;
SELECT count(*) AS pedidos FROM tienda.pedidos;
