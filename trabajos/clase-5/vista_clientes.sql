CREATE OR REPLACE VIEW tienda.v_atributos_cliente AS
WITH ventas AS (          -- valor neto de cada pedido entregado
    SELECT p.id_pedido, p.id_cliente, p.fecha_pedido, p.descuento,
           sum(d.cantidad * d.precio_unitario) * (1 - p.descuento) AS valor_neto
    FROM tienda.pedidos p
    JOIN tienda.detalle_pedido d USING (id_pedido)
    WHERE p.estado = 'entregado'
    GROUP BY p.id_pedido, p.id_cliente, p.fecha_pedido, p.descuento
),
intervalos AS (           -- días entre compras consecutivas del mismo cliente
    SELECT id_cliente,
           fecha_pedido - lag(fecha_pedido) OVER (PARTITION BY id_cliente ORDER BY fecha_pedido) AS dias_entre
    FROM ventas
),
categorias AS (
    SELECT p.id_cliente, pr.categoria, sum(d.cantidad) AS unidades,
           row_number() OVER (PARTITION BY p.id_cliente ORDER BY sum(d.cantidad) DESC, pr.categoria) AS rn
    FROM tienda.pedidos p
    JOIN tienda.detalle_pedido d USING (id_pedido)
    JOIN tienda.productos pr USING (id_producto)
    WHERE p.estado = 'entregado'
    GROUP BY p.id_cliente, pr.categoria
),
estados AS (
    SELECT id_cliente,
           count(*) AS pedidos_totales,
           avg((estado = 'devuelto')::int) AS tasa_devolucion,
           avg((estado = 'cancelado')::int) AS tasa_cancelacion
    FROM tienda.pedidos GROUP BY id_cliente
),
calif AS (
    SELECT p.id_cliente, avg(r.calificacion) AS calificacion_promedio, count(*) AS num_resenas
    FROM tienda.resenas r JOIN tienda.pedidos p USING (id_pedido)
    GROUP BY p.id_cliente
)
SELECT c.id_cliente,
       c.ciudad,
       DATE '2025-12-31' - max(v.fecha_pedido)                    AS recencia_dias,
       count(v.id_pedido)                                         AS frecuencia,
       round(coalesce(sum(v.valor_neto), 0), 0)                   AS monto_total,
       round(avg(v.valor_neto), 0)                                AS ticket_promedio,
       round(avg((v.descuento > 0)::int) * 100, 1)              AS pct_pedidos_con_descuento,
       (SELECT round(avg(i.dias_entre), 1) FROM intervalos i WHERE i.id_cliente = c.id_cliente) AS dias_promedio_entre_compras,
       (SELECT count(*) FROM categorias k WHERE k.id_cliente = c.id_cliente)                     AS num_categorias,
       (SELECT k.categoria FROM categorias k WHERE k.id_cliente = c.id_cliente AND k.rn = 1)     AS categoria_favorita,
       round(e.tasa_devolucion * 100, 1)                          AS pct_devoluciones,
       round(e.tasa_cancelacion * 100, 1)                         AS pct_cancelaciones,
       round(k.calificacion_promedio, 2)                          AS calificacion_promedio,
       DATE '2025-12-31' - c.fecha_registro                       AS antiguedad_dias
FROM tienda.clientes c
LEFT JOIN ventas  v USING (id_cliente)
LEFT JOIN estados e USING (id_cliente)
LEFT JOIN calif   k USING (id_cliente)
GROUP BY c.id_cliente, c.ciudad, c.fecha_registro, e.tasa_devolucion, e.tasa_cancelacion, k.calificacion_promedio;

SELECT * FROM tienda.v_atributos_cliente ORDER BY monto_total DESC LIMIT 5;