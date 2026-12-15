-- =====================================================================
-- Unidad 4 - Limpieza del taller
-- Deja la base como estaba antes del taller: elimina los jobs, la tabla
-- particionada y las funciones. NO toca tienda.pedidos ni los índices
-- de la Unidad 3.
-- =====================================================================
SELECT cron.unschedule(jobid) FROM cron.job;
DELETE FROM cron.job_run_details;

DROP TABLE IF EXISTS tienda.pedidos_p CASCADE;
DROP TABLE IF EXISTS tienda.pedidos_copia;
DROP TABLE IF EXISTS tienda.pedidos_por_estado CASCADE;
DROP TABLE IF EXISTS tienda.pedidos_por_cliente CASCADE;
DROP TABLE IF EXISTS tienda.detalle_p;

-- Particiones que se desconectaron (DETACH) y no se borraron
DO $$
DECLARE t text;
BEGIN
    FOR t IN SELECT tablename FROM pg_tables
              WHERE schemaname = 'tienda' AND tablename ~ '^pedidos_p_'
    LOOP
        EXECUTE format('DROP TABLE tienda.%I', t);
    END LOOP;
END
$$;

DROP FUNCTION IF EXISTS tienda.crear_particion_mes(date);
DROP FUNCTION IF EXISTS tienda.crear_particion_mes_con_default(date);
DROP FUNCTION IF EXISTS tienda.crear_particiones_futuras(int);
DROP FUNCTION IF EXISTS tienda.aplicar_retencion(int);
