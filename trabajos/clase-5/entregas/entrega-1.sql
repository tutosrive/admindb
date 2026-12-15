select id_cliente, count(*) from staging.clientes group by id_cliente having count(*) > 1;
select id_cliente from staging.clientes where email is null;
select id_cliente from staging.clientes where email !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$';

-- From PDF
SELECT count(*) AS cantidades_invalidas FROM staging.detalle_pedido WHERE NOT pg_input_is_valid(cantidad, 'integer');
SELECT percentile_cont(ARRAY[0.5, 0.9, 0.99, 0.999]) WITHIN GROUP (ORDER BY cantidad::int) AS percentiles, max(cantidad::int) AS maximo FROM staging.detalle_pedido;
SELECT p.id_pedido, p.id_cliente, p.fecha_pedido, p.descuento,sum(d.cantidad * d.precio_unitario) * (1 - p.descuento) AS valor_neto FROM tienda.pedidos p JOIN tienda.detalle_pedido d USING (id_pedido) WHERE p.estado = 'entregado' GROUP BY p.id_pedido, p.id_cliente, p.fecha_pedido, p.descuento
SELECT id_cliente, fecha_pedido, fecha_pedido - lag(fecha_pedido) OVER (PARTITION BY id_cliente ORDER BY fecha_pedido) AS dias_desde_anterior FROM ventas ORDER BY id_cliente, fecha_pedido;