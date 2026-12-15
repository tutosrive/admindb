-- =====================================================================
-- Unidad 3 · Práctica 3.2 · El dataset de recompra como vista materializada
--
-- La misma consulta de 3_2_consulta_pesada.sql, guardada como tabla de
-- resultados. Quien necesite el dataset lee esta vista y no vuelve a
-- recorrer los 2 millones de pedidos.
--
-- Ejecutar:
--   docker compose exec postgres psql -U estudiante -d tienda -c '\timing on' -f /sql/3_2_vista_materializada.sql
-- =====================================================================
DROP MATERIALIZED VIEW IF EXISTS tienda.mv_dataset_recompra;

CREATE MATERIALIZED VIEW tienda.mv_dataset_recompra AS
WITH ventas AS (
    SELECT p.id_pedido, p.id_cliente, p.fecha_pedido, p.descuento,
           sum(d.cantidad * d.precio_unitario) * (1 - p.descuento) AS valor_neto
    FROM tienda.pedidos p
    JOIN tienda.detalle_pedido d USING (id_pedido)
    WHERE p.estado = 'entregado'
      AND p.fecha_pedido < DATE '2025-10-01'
    GROUP BY p.id_pedido, p.id_cliente, p.fecha_pedido, p.descuento
),
atributos AS (
    SELECT id_cliente,
           count(*)                                    AS frecuencia,
           round(sum(valor_neto), 2)                   AS monto_total,
           round(avg(valor_neto), 2)                   AS ticket_promedio,
           DATE '2025-10-01' - max(fecha_pedido)       AS recencia_dias,
           round(100.0 * avg((descuento > 0)::int), 1) AS pct_pedidos_con_descuento
    FROM ventas
    GROUP BY id_cliente
),
etiqueta AS (
    SELECT DISTINCT id_cliente
    FROM tienda.pedidos
    WHERE estado <> 'cancelado'
      AND fecha_pedido >= DATE '2025-10-01'
      AND fecha_pedido <  DATE '2025-10-31'
)
SELECT a.*, (e.id_cliente IS NOT NULL) AS recompra_30d
FROM atributos a
LEFT JOIN etiqueta e USING (id_cliente);
