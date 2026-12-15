-- =====================================================================
-- Módulo de Bases de Datos · Unidad 1 · Práctica 1.1
-- Esquema "staging": zona de aterrizaje de los CSV tal como llegan.
-- Todas las columnas son TEXT y no hay restricciones: aquí entra TODO,
-- incluso lo que está mal. La limpieza se hace después (Práctica 1.2).
-- Ejecutar:  psql -U estudiante -d tienda -f /sql/02_staging.sql
-- =====================================================================

DROP SCHEMA IF EXISTS staging CASCADE;
CREATE SCHEMA staging;
SET search_path TO staging;

CREATE TABLE clientes (
    id_cliente TEXT, nombre TEXT, email TEXT, ciudad TEXT,
    fecha_nacimiento TEXT, fecha_registro TEXT
);

CREATE TABLE productos (
    id_producto TEXT, nombre TEXT, categoria TEXT, precio_lista TEXT, fecha_creacion TEXT
);

CREATE TABLE pedidos (
    id_pedido TEXT, id_cliente TEXT, fecha_pedido TEXT, estado TEXT,
    metodo_pago TEXT, descuento TEXT
);

CREATE TABLE detalle_pedido (
    id_pedido TEXT, id_producto TEXT, cantidad TEXT, precio_unitario TEXT
);

CREATE TABLE resenas (
    id_resena TEXT, id_pedido TEXT, id_producto TEXT, calificacion TEXT,
    texto TEXT, fecha_resena TEXT
);

-- Carga: los CSV están montados en /datos dentro del contenedor.
-- Si trabaja fuera de Docker, cambie la ruta o use \copy desde psql.
COPY clientes       FROM '/datos/clientes.csv'       WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY productos      FROM '/datos/productos.csv'      WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY pedidos        FROM '/datos/pedidos.csv'        WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY detalle_pedido FROM '/datos/detalle_pedido.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY resenas        FROM '/datos/resenas.csv'        WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- Verificación rápida
SELECT 'clientes' AS tabla, count(*) AS filas FROM clientes
UNION ALL SELECT 'productos', count(*) FROM productos
UNION ALL SELECT 'pedidos', count(*) FROM pedidos
UNION ALL SELECT 'detalle_pedido', count(*) FROM detalle_pedido
UNION ALL SELECT 'resenas', count(*) FROM resenas;
