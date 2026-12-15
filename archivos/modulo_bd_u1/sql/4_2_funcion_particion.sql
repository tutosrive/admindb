-- =====================================================================
-- Unidad 4 - Taller 4.2
-- Funciones PL/pgSQL para crear particiones de forma automática.
--
-- TAREA: complete el cuerpo de tienda.crear_particion_mes.
-- Debe:
--   1. Calcular el primer día del mes que contiene p_fecha.
--   2. Construir el nombre tienda.pedidos_p_AAAA_MM.
--   3. Si la partición ya existe, devolver 'ya existe: <nombre>'
--      sin hacer nada más (la función debe poder ejecutarse muchas
--      veces sin fallar).
--   4. Si no existe, crearla con PARTITION OF ... FOR VALUES FROM ... TO ...
--      y devolver 'creada: <nombre>'.
-- Pistas: date_trunc, to_char, to_regclass, format con %I y %L, EXECUTE.
-- Mire sql/4_1_crear_particiones.sql: ya hace casi todo esto.
-- =====================================================================
CREATE OR REPLACE FUNCTION tienda.crear_particion_mes(p_fecha date)
RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
    v_inicio date;
    v_fin    date;
    v_nombre text;
BEGIN
    v_inicio := date_trunc('month', p_fecha)::date;
    v_fin    := (v_inicio + interval '1 month')::date;
    v_nombre := 'pedidos_p_' || to_char(v_inicio, 'YYYY_MM');
    IF to_regclass('tienda.' || v_nombre) IS NOT NULL THEN
        RETURN 'ya existe: ' || v_nombre;
    END IF;
    EXECUTE format(
        'CREATE TABLE tienda.%I PARTITION OF tienda.pedidos_p
           FOR VALUES FROM (%L) TO (%L)',
        v_nombre, v_inicio, v_fin);
    RETURN 'creada: ' || v_nombre;
END
$$;

-- ---------------------------------------------------------------------
-- Esta función ya está completa: crea la partición del mes actual y
-- las de los p_meses siguientes, usando la función de arriba.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tienda.crear_particiones_futuras(p_meses int DEFAULT 2)
RETURNS SETOF text
LANGUAGE plpgsql
AS $$
DECLARE
    i int;
BEGIN
    FOR i IN 0..p_meses LOOP
        RETURN NEXT tienda.crear_particion_mes(
            (date_trunc('month', current_date) + make_interval(months => i))::date);
    END LOOP;
END
$$;
