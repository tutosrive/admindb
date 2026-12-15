CREATE INDEX ix_pedidos_cliente_fecha ON tienda.pedidos (id_cliente, fecha_pedido);
CREATE INDEX ix_pedidos_fecha ON tienda.pedidos (fecha_pedido);
CREATE INDEX ix_pedidos_en_transito ON tienda.pedidos (fecha_pedido) WHERE estado = 'en_transito';
CREATE INDEX ix_prueba_email ON tienda.clientes (email);
CREATE INDEX ix_clientes_email_lower ON tienda.clientes (lower(email));

-- Consulta CS5 reescrita
EXPLAIN (ANALYZE, BUFFERS) SELECT count(*)
FROM tienda.pedidos
WHERE fecha_pedido >= DATE '2025-11-01' 
  AND fecha_pedido < DATE '2025-12-01';