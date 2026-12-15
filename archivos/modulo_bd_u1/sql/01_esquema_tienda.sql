-- =====================================================================
-- Módulo de Bases de Datos · Unidad 1 · Práctica 1.1
-- Esquema "tienda": modelo relacional limpio con restricciones de integridad
-- Motor: PostgreSQL 16
-- Ejecutar:  psql -U estudiante -d tienda -f /sql/01_esquema_tienda.sql
-- =====================================================================

DROP SCHEMA IF EXISTS tienda CASCADE;
CREATE SCHEMA tienda;
SET search_path TO tienda;

-- ---------------------------------------------------------------------
-- CLIENTES
-- ---------------------------------------------------------------------
CREATE TABLE clientes (
    id_cliente        INTEGER      PRIMARY KEY,
    nombre            VARCHAR(100) NOT NULL,
    email             VARCHAR(150) NOT NULL UNIQUE
                      CHECK (email ~ '^[^\s@]+@[^\s@]+\.[^\s@]+$'),   -- formato básico, sin espacios
    ciudad            VARCHAR(60)  NOT NULL,
    fecha_nacimiento  DATE
                      CHECK (fecha_nacimiento BETWEEN DATE '1920-01-01' AND DATE '2010-12-31'),
    fecha_registro    DATE         NOT NULL
);

-- ---------------------------------------------------------------------
-- PRODUCTOS
-- ---------------------------------------------------------------------
CREATE TABLE productos (
    id_producto     INTEGER       PRIMARY KEY,
    nombre          VARCHAR(120)  NOT NULL,
    categoria       VARCHAR(40)   NOT NULL,
    precio_lista    NUMERIC(12,2) NOT NULL CHECK (precio_lista > 0),   -- pesos colombianos
    fecha_creacion  DATE          NOT NULL
);

-- ---------------------------------------------------------------------
-- PEDIDOS
-- La extracción de datos se hizo el 2025-12-31: ninguna fecha puede ser posterior.
-- ---------------------------------------------------------------------
CREATE TABLE pedidos (
    id_pedido     INTEGER      PRIMARY KEY,
    id_cliente    INTEGER      NOT NULL REFERENCES clientes (id_cliente),
    fecha_pedido  DATE         NOT NULL
                  CHECK (fecha_pedido BETWEEN DATE '2023-01-01' AND DATE '2025-12-31'),
    estado        VARCHAR(20)  NOT NULL
                  CHECK (estado IN ('entregado', 'cancelado', 'devuelto', 'en_transito')),
    metodo_pago   VARCHAR(20)  NOT NULL
                  CHECK (metodo_pago IN ('tarjeta_credito', 'tarjeta_debito', 'pse', 'nequi', 'contraentrega')),
    descuento     NUMERIC(4,3) NOT NULL DEFAULT 0
                  CHECK (descuento >= 0 AND descuento < 1)            -- fracción: 0.15 = 15 %
);

-- ---------------------------------------------------------------------
-- DETALLE_PEDIDO  (tabla puente pedidos–productos)
-- ---------------------------------------------------------------------
CREATE TABLE detalle_pedido (
    id_pedido        INTEGER       NOT NULL REFERENCES pedidos (id_pedido),
    id_producto      INTEGER       NOT NULL REFERENCES productos (id_producto),
    cantidad         INTEGER       NOT NULL CHECK (cantidad >= 1),
    precio_unitario  NUMERIC(12,2) NOT NULL CHECK (precio_unitario > 0),
    PRIMARY KEY (id_pedido, id_producto)
);

-- ---------------------------------------------------------------------
-- RESEÑAS  (una reseña se hace sobre un producto de un pedido concreto)
-- ---------------------------------------------------------------------
CREATE TABLE resenas (
    id_resena     INTEGER   PRIMARY KEY,
    id_pedido     INTEGER   NOT NULL,
    id_producto   INTEGER   NOT NULL,
    calificacion  SMALLINT  NOT NULL CHECK (calificacion BETWEEN 1 AND 5),
    texto         TEXT,                                               -- puede no tener texto
    fecha_resena  DATE      NOT NULL,
    FOREIGN KEY (id_pedido, id_producto) REFERENCES detalle_pedido (id_pedido, id_producto)
);

-- Índices para las llaves foráneas (PostgreSQL no los crea automáticamente)
CREATE INDEX ix_pedidos_cliente   ON pedidos (id_cliente);
CREATE INDEX ix_detalle_producto  ON detalle_pedido (id_producto);
CREATE INDEX ix_resenas_detalle   ON resenas (id_pedido, id_producto);

COMMENT ON SCHEMA tienda IS 'Caso e-commerce TiendaCafé: datos limpios con integridad garantizada';
