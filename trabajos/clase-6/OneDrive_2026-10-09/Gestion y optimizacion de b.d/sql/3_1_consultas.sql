-- =====================================================================
-- Unidad 3 · Práctica 3.1 · Las cinco consultas que hay que acelerar
--
-- No ejecute este archivo completo. Copie cada consulta en psql y
-- antepóngale  EXPLAIN (ANALYZE, BUFFERS)  para medirla.
-- =====================================================================

-- C1. "Mis pedidos recientes": lo que ve un cliente al entrar a su cuenta.
SELECT *
FROM tienda.pedidos
WHERE id_cliente = 3
  AND fecha_pedido >= DATE '2025-10-01';

-- C2. Ventas por día del último mes: el tablero de la gerencia.
SELECT fecha_pedido, count(*) AS pedidos
FROM tienda.pedidos
WHERE fecha_pedido >= DATE '2025-12-01'
GROUP BY fecha_pedido
ORDER BY fecha_pedido;

-- C3. Pedidos en tránsito: la pantalla de logística, que se refresca cada minuto.
SELECT id_pedido, id_cliente, fecha_pedido
FROM tienda.pedidos
WHERE estado = 'en_transito'
ORDER BY fecha_pedido;

-- C4. Buscar un cliente por correo: servicio al cliente escribe el correo
--     como se lo dictan, sin fijarse en mayúsculas.
SELECT *
FROM tienda.clientes
WHERE lower(email) = 'juan.torres48211@correo.com';

-- C5. Pedidos de noviembre: una consulta escrita por un analista.
SELECT count(*)
FROM tienda.pedidos
WHERE date_trunc('month', fecha_pedido) = DATE '2025-11-01';
