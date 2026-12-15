-- =====================================================================
-- Parcial ABD 2026-2 - Semilla del estudiante
-- Uso:
--   docker compose exec postgres psql -U estudiante -d tienda -v codigo=SU_CODIGO -f /sql/p0_semilla.sql
-- Crea el esquema parcial con SUS datos y SUS incidentes. Volver a
-- ejecutarlo borra todo lo que haya hecho en el esquema parcial y
-- queda registrado en la bitácora.
-- =====================================================================
\set ON_ERROR_STOP on
\set QUIET on
\if :{?codigo}
\else
  \echo 'Falta el código: agregue -v codigo=SU_CODIGO'
  \quit
\endif
\ir p_funciones.sql
SET client_min_messages = warning;
SET max_parallel_workers_per_gather = 0;
\echo 'Generando sus datos (1 a 2 minutos)...'

SET parcial.codigo = :'codigo';
DO $$ BEGIN PERFORM set_config('parcial.ref', to_char(date_trunc('month', current_date), 'YYYY-MM-DD'), false); END $$;

-- Roles: se recrean en cada ejecución. Si un rol tiene objetos en otra
-- base (por ejemplo, la base de rescate del Ticket 2), se reinicia en vez
-- de borrarlo.
DO $$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['app_reportes','app_ventas','app_logistica','app_soporte',
                           'contratista_ana','contratista_luis','contratista_marta','contratista_jorge',
                           'auditor_externo']
  LOOP
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('DROP OWNED BY %I', r);
      BEGIN
        EXECUTE format('DROP ROLE %I', r);
      EXCEPTION WHEN dependent_objects_still_exist THEN
        EXECUTE format('ALTER ROLE %I NOSUPERUSER NOCREATEROLE NOCREATEDB LOGIN', r);
        EXECUTE format('ALTER ROLE %I RESET ALL', r);
        RAISE WARNING 'El rol % tiene objetos en otra base; se reinició en lugar de borrarlo. Borre esa base (por ejemplo, rescate) si ya no la necesita.', r;
      END;
    END IF;
  END LOOP;
END $$;

-- Limpia el trabajo de una ejecución anterior: archivo y jobs programados
DROP SCHEMA IF EXISTS parcial_archivo CASCADE;
DO $$
BEGIN
  IF to_regclass('cron.job') IS NOT NULL THEN
    PERFORM cron.unschedule(jobid) FROM cron.job WHERE command ILIKE '%parcial%';
  END IF;
END $$;

DO $$ BEGIN PERFORM parcial_ctl.generar(current_setting('parcial.codigo'), current_setting('parcial.ref')::date, 'parcial'); END $$;

DO $$
DECLARE
  p jsonb := parcial_ctl.parametros(current_setting('parcial.codigo'));
  r text;
BEGIN
  -- Roles de aplicación con sus permisos legítimos
  FOREACH r IN ARRAY ARRAY['app_reportes','app_ventas','app_logistica','app_soporte'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('CREATE ROLE %I LOGIN', r);
    END IF;
    EXECUTE format('ALTER ROLE %I PASSWORD %L', r, initcap(substr(r,5)) || '2026!');
  END LOOP;
  GRANT USAGE ON SCHEMA parcial TO app_reportes, app_ventas, app_logistica, app_soporte;
  GRANT SELECT ON parcial.pedidos, parcial.pagos, parcial.v_reporte TO app_reportes;
  GRANT SELECT, INSERT ON parcial.pedidos, parcial.pagos TO app_ventas;
  GRANT SELECT ON parcial.pedidos TO app_logistica;
  GRANT UPDATE (estado) ON parcial.pedidos TO app_logistica;
  GRANT SELECT ON parcial.pedidos, parcial.eventos TO app_soporte;

  -- El incidente de seguridad: un rol con privilegios de más
  EXECUTE format('GRANT UPDATE, DELETE, TRUNCATE ON parcial.pagos TO %I', p->>'rol_excedido');
  EXECUTE format('ALTER ROLE %I CREATEROLE', p->>'rol_excedido');

  -- Contratistas: cada uno es dueño de una tabla de reportes
  FOREACH r IN ARRAY ARRAY['contratista_ana','contratista_luis','contratista_marta','contratista_jorge']
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('CREATE ROLE %I LOGIN', r);
    END IF;
    EXECUTE format('ALTER ROLE %I PASSWORD %L', r, 'Temporal2026!');
    EXECUTE format('GRANT USAGE ON SCHEMA parcial TO %I', r);
    EXECUTE format('GRANT SELECT ON parcial.pedidos TO %I', r);
    EXECUTE format('CREATE TABLE parcial.%I AS
                      SELECT fecha_pedido, count(*) AS pedidos, sum(total) AS ventas
                      FROM parcial.pedidos WHERE id_pedido %% 4 = %s GROUP BY 1',
                   'reporte_' || substr(r, 13), length(r) % 4);
    EXECUTE format('ALTER TABLE parcial.%I OWNER TO %I', 'reporte_' || substr(r, 13), r);
  END LOOP;
END $$;

INSERT INTO parcial_ctl.bitacora (evento, codigo, ref)
VALUES ('semilla', current_setting('parcial.codigo'), current_setting('parcial.ref')::date);

\echo ''
\echo 'Listo. Copie esta línea al inicio de su entregable:'
\echo ''
\pset tuples_only on
\pset format unaligned
SELECT parcial_ctl.linea_parametros(current_setting('parcial.codigo'), current_setting('parcial.ref')::date);
\pset tuples_only off
\pset format aligned
SELECT relname AS tabla, n_live_tup AS filas_aprox
FROM pg_stat_user_tables WHERE schemaname = 'parcial' ORDER BY relname;
