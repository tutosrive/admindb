-- PRÁCTICA 1.2 · LIMPIEZA  staging -> tienda
-- El objetivo es vaciar tienda y volver a poblarla

BEGIN;
TRUNCATE tienda.resenas, tienda.detalle_pedido, tienda.pedidos, tienda.productos, tienda.clientes;
 
-- Descartar 6 clientes por no tener correo haría perder sus pedidos, así que se permite NULL.
-- UNIQUE en PostgreSQL admite varios NULL.
ALTER TABLE tienda.clientes ALTER COLUMN email DROP NOT NULL;
 
-- ---------------- CLIENTES ----------------
INSERT INTO tienda.clientes (id_cliente, nombre, email, ciudad, fecha_nacimiento, fecha_registro)
WITH sin_dup_exactos AS (
    SELECT DISTINCT * FROM staging.clientes
),
normalizados AS (
    SELECT id_cliente::int AS id_cliente,
           trim(nombre)                          AS nombre,
           nullif(lower(trim(email)), '')        AS email,
           -- ciudad: sin tildes, minúsculas, sin espacios, y luego mapeo a forma canónica
           CASE lower(trim(translate(ciudad, 'áéíóúÁÉÍÓÚ', 'aeiouAEIOU')))
                WHEN 'bogota'              THEN 'Bogotá'
                WHEN 'bogota d.c.'         THEN 'Bogotá'
                WHEN 'medellin'            THEN 'Medellín'
                WHEN 'cali'                THEN 'Cali'
                WHEN 'santiago de cali'    THEN 'Cali'
                WHEN 'manizales'           THEN 'Manizales'
                WHEN 'pereira'             THEN 'Pereira'
                WHEN 'barranquilla'        THEN 'Barranquilla'
                WHEN 'b/quilla'            THEN 'Barranquilla'
                WHEN 'bucaramanga'         THEN 'Bucaramanga'
                WHEN 'cartagena'           THEN 'Cartagena'
                WHEN 'cartagena de indias' THEN 'Cartagena'
           END                                   AS ciudad,
           -- fecha de nacimiento inválida o imposible -> NULL (la columna lo permite)
           CASE WHEN pg_input_is_valid(fecha_nacimiento, 'date')
                 AND fecha_nacimiento::date BETWEEN DATE '1920-01-01' AND DATE '2010-12-31'
                THEN fecha_nacimiento::date END AS fecha_nacimiento,
           -- fecha de registro: dos formatos posibles
           CASE WHEN fecha_registro ~ '^\d{2}/\d{2}/\d{4}$' THEN to_date(fecha_registro, 'DD/MM/YYYY')
                ELSE fecha_registro::date END   AS fecha_registro
    FROM sin_dup_exactos
),
-- mismo correo con distinto id: se conserva el registro más antiguo
ranqueados AS (
    SELECT *, row_number() OVER (PARTITION BY coalesce(email, 'id:' || id_cliente)
                                 ORDER BY fecha_registro, id_cliente) AS rn
    FROM normalizados
)
SELECT id_cliente, nombre, email, ciudad, fecha_nacimiento, fecha_registro
FROM ranqueados WHERE rn = 1;
 
-- ---------------- PRODUCTOS ----------------
-- El precio negativo o nulo se recupera del precio con el que efectivamente se vendió.
INSERT INTO tienda.productos (id_producto, nombre, categoria, precio_lista, fecha_creacion)
WITH base AS (
    SELECT id_producto::int AS id_producto,
           trim(nombre)     AS nombre,
           CASE lower(trim(translate(categoria, 'áéíóúÁÉÍÓÚ', 'aeiouAEIOU')))
                WHEN 'electronica' THEN 'Electrónica'
                WHEN 'hogar'       THEN 'Hogar'
                WHEN 'cafe'        THEN 'Café'
                WHEN 'deportes'    THEN 'Deportes'
                WHEN 'deporte'     THEN 'Deportes'
                WHEN 'libros'      THEN 'Libros'
                WHEN 'moda'        THEN 'Moda'
           END AS categoria,
           -- '$1.250.000' -> 1250000 ; los precios del CSV son enteros en COP
           nullif(replace(replace(trim(precio_lista), '$', ''), '.', ''), '')::numeric AS precio_raw,
           fecha_creacion::date AS fecha_creacion
    FROM staging.productos
    WHERE nombre NOT LIKE '%(copia)'          -- id repetido: se descarta la copia
),
precio_vendido AS (
    SELECT id_producto::int AS id_producto,
           percentile_cont(0.5) WITHIN GROUP (ORDER BY precio_unitario::numeric) AS mediana
    FROM staging.detalle_pedido
    WHERE nullif(precio_unitario, '') IS NOT NULL
    GROUP BY 1
)
SELECT b.id_producto, b.nombre, b.categoria,
       CASE WHEN b.precio_raw > 0 THEN b.precio_raw ELSE pv.mediana END,
       b.fecha_creacion
FROM base b LEFT JOIN precio_vendido pv USING (id_producto);

-- ---------------- PEDIDOS ----------------
INSERT INTO tienda.pedidos (id_pedido, id_cliente, fecha_pedido, estado, metodo_pago, descuento)
WITH base AS (
    SELECT DISTINCT
           id_pedido::int  AS id_pedido,
           id_cliente::int AS id_cliente,
           fecha_pedido::date AS fecha_pedido,
           CASE lower(trim(translate(estado, 'áéíóú', 'aeiou')))
                WHEN 'entregado'   THEN 'entregado'
                WHEN 'entregdo'    THEN 'entregado'
                WHEN 'cancelado'   THEN 'cancelado'
                WHEN 'devuelto'    THEN 'devuelto'
                WHEN 'en_transito' THEN 'en_transito'
                WHEN 'en transito' THEN 'en_transito'
           END AS estado,
           trim(metodo_pago) AS metodo_pago,
           CASE WHEN descuento::numeric >= 1 AND descuento::numeric <= 100
                     AND descuento::numeric = round(descuento::numeric)
                THEN descuento::numeric / 100          -- 15 -> 0.15 : venía como porcentaje
                WHEN descuento::numeric >= 0 AND descuento::numeric < 1
                THEN descuento::numeric
                ELSE 0                                  -- 1.5 y -0.1: irrecuperables; se asume sin descuento
           END AS descuento
    FROM staging.pedidos
)
SELECT b.*
FROM base b
WHERE b.fecha_pedido <= DATE '2025-12-31'                                         -- fechas futuras fuera
  AND EXISTS (SELECT 1 FROM tienda.clientes c WHERE c.id_cliente = b.id_cliente); -- huérfanos fuera
-- Nota: los pedidos anteriores al registro del cliente se conservan y se reportan (ver perfilado);
-- lo más probable es que la fecha errónea sea la de registro, no la del pedido.

-- ---------------- DETALLE_PEDIDO ----------------
INSERT INTO tienda.detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario)
SELECT DISTINCT
       d.id_pedido::int, d.id_producto::int, d.cantidad::int,
       coalesce(nullif(d.precio_unitario, '')::numeric, p.precio_lista)   -- imputación con precio de lista
FROM staging.detalle_pedido d
JOIN tienda.productos p ON p.id_producto = d.id_producto::int             -- producto inexistente fuera
JOIN tienda.pedidos  pe ON pe.id_pedido  = d.id_pedido::int               -- pedido inexistente o descartado fuera
WHERE d.cantidad::int BETWEEN 1 AND 50;   -- <=0 inválido; >50 atípico (p99.9 ≈ 4). Decisión: eliminar.
 

COMMIT;

SELECT t.tabla, t.antes, t.despues, t.antes - t.despues AS descartadas
FROM (VALUES
  ('clientes', (SELECT count(*) FROM staging.clientes), (SELECT count(*) FROM tienda.clientes)),
  ('productos', (SELECT count(*) FROM staging.productos),(SELECT count(*) FROM tienda.productos)),
  ('pedidos', (SELECT count(*) FROM staging.pedidos),(SELECT count(*) FROM tienda.pedidos))
) AS t(tabla, antes, despues);