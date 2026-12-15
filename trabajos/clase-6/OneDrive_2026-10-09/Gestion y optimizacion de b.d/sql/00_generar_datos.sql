-- =====================================================================
-- Módulo de Bases de Datos · Unidad 3 · Datos del caso TiendaCafé a escala
--
-- TiendaCafé creció: 200.000 clientes y 2 millones de pedidos.
-- Este script reconstruye el esquema "tienda" de la Unidad 1 con ese
-- volumen. Los datos se generan dentro de PostgreSQL (no hay CSV) y son
-- siempre los mismos: cada valor se calcula a partir del identificador
-- de la fila, así que todos los equipos del curso obtienen los mismos
-- resultados.
--
-- Ejecutar (tarda entre 1 y 3 minutos):
--   docker compose exec postgres psql -U estudiante -d tienda -f /sql/00_generar_datos.sql
--
-- Se puede repetir: borra el esquema y lo vuelve a crear.
-- OJO: la tabla pedidos queda SIN índices secundarios a propósito.
--      Crearlos es el trabajo del Taller 3.0 y de la Práctica 3.1.
-- =====================================================================

\set ON_ERROR_STOP on
\timing off
SET client_min_messages = warning;

DROP SCHEMA IF EXISTS tienda CASCADE;
CREATE SCHEMA tienda;
SET search_path TO tienda;

-- Número "al azar" entre 0 y 1 que depende solo de (i, sal): la misma
-- fila recibe siempre el mismo valor, en cualquier computador.
CREATE FUNCTION azar(i bigint, sal int) RETURNS double precision
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS
$$ SELECT (hashint8extended(i, sal) & 2147483647) / 2147483648.0 $$;

-- ---------------------------------------------------------------------
-- Tablas: las mismas columnas y restricciones de la Unidad 1
-- ---------------------------------------------------------------------
CREATE TABLE clientes (
    id_cliente        INTEGER      PRIMARY KEY,
    nombre            VARCHAR(80)  NOT NULL,
    email             VARCHAR(120),
    ciudad            VARCHAR(40)  NOT NULL,
    fecha_nacimiento  DATE,
    fecha_registro    DATE         NOT NULL
);

CREATE TABLE productos (
    id_producto     INTEGER       PRIMARY KEY,
    nombre          VARCHAR(80)   NOT NULL,
    categoria       VARCHAR(30)   NOT NULL,
    precio_lista    NUMERIC(12,2) NOT NULL CHECK (precio_lista > 0),
    fecha_creacion  DATE          NOT NULL
);

CREATE TABLE pedidos (
    id_pedido     INTEGER      NOT NULL,
    id_cliente    INTEGER      NOT NULL,
    fecha_pedido  DATE         NOT NULL
                  CHECK (fecha_pedido BETWEEN DATE '2023-01-01' AND DATE '2025-12-31'),
    estado        VARCHAR(20)  NOT NULL
                  CHECK (estado IN ('entregado', 'cancelado', 'devuelto', 'en_transito')),
    metodo_pago   VARCHAR(20)  NOT NULL
                  CHECK (metodo_pago IN ('tarjeta_credito', 'tarjeta_debito', 'pse', 'nequi', 'contraentrega')),
    descuento     NUMERIC(4,3) NOT NULL DEFAULT 0
                  CHECK (descuento >= 0 AND descuento < 1)
);

CREATE TABLE detalle_pedido (
    id_pedido        INTEGER       NOT NULL,
    id_producto      INTEGER       NOT NULL,
    cantidad         INTEGER       NOT NULL CHECK (cantidad >= 1),
    precio_unitario  NUMERIC(12,2) NOT NULL CHECK (precio_unitario > 0)
);

-- Existencias por producto: se usa en la Práctica 3.3 (concurrencia)
CREATE TABLE inventario (
    id_producto  INTEGER PRIMARY KEY,
    existencias  INTEGER NOT NULL CHECK (existencias >= 0)
);

-- ---------------------------------------------------------------------
\echo '1/6  productos (88 filas)'
-- ---------------------------------------------------------------------
INSERT INTO productos (id_producto, nombre, categoria, precio_lista, fecha_creacion)
WITH base(categoria, pmin, pmax, con_premium, nombres) AS (VALUES
  ('Electrónica', 80000, 3500000, true,
     ARRAY['Audífonos inalámbricos','Parlante bluetooth','Teclado mecánico','Mouse ergonómico',
           'Monitor 24 pulgadas','Cargador rápido','Disco SSD 1TB','Cámara web HD',
           'Smartwatch','Tablet 10 pulgadas','Router WiFi 6','Power bank 20000mAh']),
  ('Hogar', 25000, 900000, true,
     ARRAY['Juego de sábanas','Lámpara de escritorio','Set de ollas','Cafetera de goteo',
           'Licuadora','Cortinas blackout','Organizador de closet','Almohada viscoelástica',
           'Termo de acero','Tapete de sala']),
  ('Café', 18000, 120000, true,
     ARRAY['Café de origen Caldas 500g','Café tostado medio 250g','Café especial Huila 340g',
           'Café en grano Nariño 500g','Cápsulas de café x20','Café descafeinado 250g',
           'Molinillo manual','Prensa francesa','Filtros de papel x100','Café orgánico 454g']),
  ('Deportes', 30000, 1200000, false,
     ARRAY['Balón de fútbol','Mancuernas 5kg','Colchoneta de yoga','Bicicleta estática',
           'Guantes de gimnasio','Botella deportiva','Cuerda para saltar','Banda elástica']),
  ('Libros', 35000, 180000, false,
     ARRAY['Novela colombiana','Libro de cocina','Guía de Python','Manual de SQL',
           'Libro infantil ilustrado','Biografía','Libro de estadística','Cuentos cortos']),
  ('Moda', 40000, 450000, false,
     ARRAY['Camiseta algodón','Jean clásico','Chaqueta impermeable','Tenis urbanos',
           'Gorra','Morral','Buzo con capota','Medias x3'])
),
lista AS (
  SELECT b.categoria, b.pmin, b.pmax, n.nombre || v.sufijo AS nombre, v.factor,
         row_number() OVER (ORDER BY b.categoria, n.ord, v.factor) AS id
  FROM base b
  CROSS JOIN LATERAL unnest(b.nombres) WITH ORDINALITY AS n(nombre, ord)
  CROSS JOIN LATERAL (VALUES ('', 1.0), (' Premium', 1.5)) AS v(sufijo, factor)
  WHERE v.factor = 1.0 OR b.con_premium
)
SELECT id, nombre, categoria,
       round((pmin + (pmax - pmin) * power(azar(id, 1), 2) )::numeric * factor, -2),
       DATE '2022-01-01' + floor(azar(id, 2) * 365)::int
FROM lista;

INSERT INTO inventario SELECT id_producto, 100 FROM productos;

-- ---------------------------------------------------------------------
\echo '2/6  clientes (200.000 filas)'
-- ---------------------------------------------------------------------
INSERT INTO clientes (id_cliente, nombre, email, ciudad, fecha_nacimiento, fecha_registro)
WITH n AS (SELECT ARRAY['Ana','Luis','María','Carlos','Laura','Andrés','Sofía','Juan','Camila','Diego',
                        'Valentina','Felipe','Daniela','Santiago','Paula','Mateo','Natalia','Julián',
                        'Carolina','Sebastián','Isabella','David','Mariana','Jorge','Lucía'] AS nombres,
                  ARRAY['Gómez','Rodríguez','Martínez','López','García','Hernández','Ramírez','Torres',
                        'Castaño','Giraldo','Ospina','Cardona','Londoño','Mejía','Valencia','Arango',
                        'Salazar','Henao','Marín','Zuluaga'] AS apellidos),
g AS (
  SELECT i,
         nombres[1 + floor(azar(i, 11) * 25)::int]   AS nom,
         apellidos[1 + floor(azar(i, 12) * 20)::int] AS ape,
         azar(i, 13) AS u_ciudad, azar(i, 14) AS u_correo
  FROM generate_series(1, 200000) AS s(i), n
)
SELECT i,
       nom || ' ' || ape,
       -- El correo llega como lo escribió cada cliente: una parte en minúsculas,
       -- otra con mayúsculas iniciales y otra todo en mayúsculas.
       CASE WHEN u_correo < 0.02 THEN NULL
            WHEN u_correo < 0.62 THEN lower(translate(nom || '.' || ape, 'áéíóúñÁÉÍÓÚÑ', 'aeiounAEIOUN')) || i || '@correo.com'
            WHEN u_correo < 0.92 THEN translate(nom || '.' || ape, 'áéíóúñÁÉÍÓÚÑ', 'aeiounAEIOUN') || i || '@Correo.com'
            ELSE upper(translate(nom || '.' || ape, 'áéíóúñÁÉÍÓÚÑ', 'aeiounAEIOUN')) || i || '@CORREO.COM'
       END,
       CASE WHEN u_ciudad < 0.30 THEN 'Bogotá'       WHEN u_ciudad < 0.52 THEN 'Medellín'
            WHEN u_ciudad < 0.66 THEN 'Cali'         WHEN u_ciudad < 0.76 THEN 'Barranquilla'
            WHEN u_ciudad < 0.84 THEN 'Manizales'    WHEN u_ciudad < 0.92 THEN 'Pereira'
            WHEN u_ciudad < 0.96 THEN 'Bucaramanga'  ELSE 'Cartagena' END,
       DATE '1955-01-01' + floor(azar(i, 15) * 18250)::int,
       DATE '2020-01-01' + floor(azar(i, 16) * 1095)::int
FROM g;

-- ---------------------------------------------------------------------
\echo '3/6  pedidos (2.000.000 de filas)'
-- ---------------------------------------------------------------------
-- Los identificadores siguen el orden de las fechas, como en una tienda
-- real: el pedido 1 es el más antiguo y el 2.000.000 el más reciente.
INSERT INTO pedidos (id_pedido, id_cliente, fecha_pedido, estado, metodo_pago, descuento)
WITH g AS (
  SELECT i,
         -- unos pocos clientes compran mucho y la mayoría compra poco
         1 + floor(200000 * power(azar(i, 21), 1.5))::int               AS id_cliente,
         -- la tienda vende cada año un poco más
         DATE '2023-01-01' + floor(1096 * power(azar(i, 22), 0.8))::int AS fecha_pedido,
         azar(i, 23) AS u_estado, azar(i, 24) AS u_pago, azar(i, 25) AS u_desc
  FROM generate_series(1, 2000000) AS s(i)
)
SELECT row_number() OVER (ORDER BY fecha_pedido, i)::int,
       id_cliente,
       fecha_pedido,
       CASE WHEN fecha_pedido >= DATE '2025-12-22' AND u_estado < 0.90 THEN 'en_transito'
            WHEN u_estado < 0.06 THEN 'cancelado'
            WHEN u_estado < 0.10 THEN 'devuelto'
            ELSE 'entregado' END,
       CASE WHEN u_pago < 0.35 THEN 'tarjeta_credito' WHEN u_pago < 0.55 THEN 'tarjeta_debito'
            WHEN u_pago < 0.75 THEN 'pse'             WHEN u_pago < 0.93 THEN 'nequi'
            ELSE 'contraentrega' END,
       CASE WHEN u_desc < 0.70 THEN 0 WHEN u_desc < 0.85 THEN 0.05
            WHEN u_desc < 0.95 THEN 0.10 ELSE 0.15 END
FROM g;

ALTER TABLE pedidos ADD PRIMARY KEY (id_pedido);

-- ---------------------------------------------------------------------
\echo '4/6  detalle_pedido (unos 3,3 millones de filas)'
-- ---------------------------------------------------------------------
-- Cada pedido lleva 1, 2 o 3 productos distintos.
INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario)
WITH g AS (
  SELECT p.id_pedido,
         CASE WHEN azar(p.id_pedido, 31) < 0.50 THEN 1
              WHEN azar(p.id_pedido, 31) < 0.85 THEN 2 ELSE 3 END  AS n_items,
         floor(88 * power(azar(p.id_pedido, 32), 1.3))::int        AS primero,  -- 0..87
         1 + floor(29 * azar(p.id_pedido, 33))::int                AS salto     -- 1..29
  FROM pedidos p
)
SELECT g.id_pedido, pr.id_producto,
       1 + floor(4 * power(azar(g.id_pedido * 3 + k, 34), 2.5))::int,
       pr.precio_lista
FROM g
CROSS JOIN generate_series(1, 3) AS k
JOIN productos pr ON pr.id_producto = 1 + (g.primero + (k - 1) * g.salto) % 88
WHERE k <= g.n_items;

ALTER TABLE detalle_pedido ADD PRIMARY KEY (id_pedido, id_producto);

-- ---------------------------------------------------------------------
\echo '5/6  llaves foráneas'
-- ---------------------------------------------------------------------
ALTER TABLE pedidos        ADD FOREIGN KEY (id_cliente)  REFERENCES clientes (id_cliente);
ALTER TABLE detalle_pedido ADD FOREIGN KEY (id_pedido)   REFERENCES pedidos (id_pedido);
ALTER TABLE detalle_pedido ADD FOREIGN KEY (id_producto) REFERENCES productos (id_producto);
ALTER TABLE inventario     ADD FOREIGN KEY (id_producto) REFERENCES productos (id_producto);

-- Los pedidos nuevos (prácticas 3.2 y 3.3) toman su número de aquí
CREATE SEQUENCE seq_pedidos START 2000001;

-- ---------------------------------------------------------------------
\echo '6/6  estadísticas (VACUUM ANALYZE)'
-- ---------------------------------------------------------------------
VACUUM (ANALYZE) clientes;
VACUUM (ANALYZE) productos;
VACUUM (ANALYZE) pedidos;
VACUUM (ANALYZE) detalle_pedido;
VACUUM (ANALYZE) inventario;

COMMENT ON SCHEMA tienda IS 'Caso TiendaCafé a escala (Unidad 3): 200.000 clientes, 2.000.000 de pedidos';

\echo ''
\echo 'Listo. Tamaño de cada tabla:'
SELECT c.relname                                        AS tabla,
       to_char(c.reltuples::bigint, 'FM9G999G999')      AS filas_aprox,
       pg_size_pretty(pg_table_size(c.oid))             AS datos,
       pg_size_pretty(pg_indexes_size(c.oid))           AS indices
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'tienda' AND c.relkind = 'r'
ORDER BY pg_table_size(c.oid) DESC;
