-- =====================================================================
-- Parcial ABD 2026-2 - Firma y mediciones finales
-- Uso (al terminar, y cada vez que quiera ver su avance):
--   docker compose exec postgres psql -U estudiante -d tienda -v codigo=SU_CODIGO -f /sql/p9_firma.sql
-- Mide el estado real de su base. No dice si está bien o mal: el
-- profesor compara estos valores con los que corresponden a su código.
-- Pegue la salida completa al final de su entregable.
-- =====================================================================
\set QUIET on
\if :{?codigo}
\else
  \echo 'Falta el código: agregue -v codigo=SU_CODIGO'
  \quit
\endif
SET client_min_messages = warning;
SET max_parallel_workers_per_gather = 0;
SET parcial.codigo = :'codigo';

CREATE TEMP TABLE IF NOT EXISTS _firma (n serial, linea text);
TRUNCATE _firma;

DO $$
DECLARE
  c   text := current_setting('parcial.codigo');
  p   jsonb := parcial_ctl.parametros(c);
  ref date := (SELECT ref FROM parcial_ctl.bitacora WHERE evento = 'semilla' ORDER BY id DESC LIMIT 1);
  t_semilla timestamptz := (SELECT max(momento) FROM parcial_ctl.bitacora WHERE evento = 'semilla');
  ex  text := p->>'rol_excedido';
  exc text := p->>'excontratista';
  tabla_exc text := 'reporte_' || substr(p->>'excontratista', 13);
  v   text; v2 text; n bigint; n2 bigint; j json; ok boolean;
  plan jsonb;
BEGIN
  INSERT INTO _firma(linea) VALUES (parcial_ctl.linea_parametros(c, ref));
  INSERT INTO _firma(linea) SELECT format('BITACORA|semillas=%s|codigos=%s|incidente=%s|ultima_semilla=%s',
         count(*) FILTER (WHERE evento='semilla'),
         string_agg(DISTINCT codigo, ',') FILTER (WHERE evento='semilla'),
         coalesce(to_char(max(momento) FILTER (WHERE evento='incidente'),'YYYY-MM-DD HH24:MI:SS'),'no'),
         to_char(t_semilla,'YYYY-MM-DD HH24:MI:SS'))
  FROM parcial_ctl.bitacora;

  -- ------------------------------ T1 ------------------------------
  SELECT string_agg(x, ',') INTO v FROM unnest(ARRAY['UPDATE','DELETE','TRUNCATE']) x
   WHERE EXISTS (SELECT 1 FROM pg_roles WHERE rolname = ex)
     AND has_table_privilege(ex, 'parcial.pagos', x);
  SELECT rolcreaterole::text INTO v2 FROM pg_roles WHERE rolname = ex;
  SELECT count(*) INTO n FROM pg_db_role_setting s JOIN pg_roles r ON r.oid = s.setrole
   WHERE r.rolname = ex AND 'log_statement=all' = ANY (s.setconfig);
  -- permisos legítimos que deben seguir existiendo
  SELECT count(*) INTO n2 FROM (VALUES
     ('app_reportes','parcial.pedidos','SELECT'), ('app_reportes','parcial.pagos','SELECT'),
     ('app_reportes','parcial.v_reporte','SELECT'),
     ('app_ventas','parcial.pedidos','SELECT'), ('app_ventas','parcial.pedidos','INSERT'),
     ('app_ventas','parcial.pagos','SELECT'),   ('app_ventas','parcial.pagos','INSERT'),
     ('app_logistica','parcial.pedidos','SELECT'),
     ('app_soporte','parcial.pedidos','SELECT'), ('app_soporte','parcial.eventos','SELECT')) l(r,t,pr)
   WHERE NOT (EXISTS (SELECT 1 FROM pg_roles WHERE rolname = l.r)
              AND to_regclass(l.t) IS NOT NULL
              AND has_table_privilege(l.r, l.t, l.pr));
  IF NOT (EXISTS (SELECT 1 FROM pg_roles WHERE rolname='app_logistica')
          AND to_regclass('parcial.pedidos') IS NOT NULL
          AND has_column_privilege('app_logistica','parcial.pedidos','estado','UPDATE')) THEN
    n2 := n2 + 1;
  END IF;
  INSERT INTO _firma(linea) VALUES (format('MEDIDA|T1|excedido=%s|privilegios_extra=%s|createrole=%s|log_all=%s|legitimos_faltantes=%s',
     ex, coalesce(v,'ninguno'), coalesce(v2,'rol_no_existe'), n, n2));

  SELECT count(*) INTO n FROM pg_roles WHERE rolname = exc;
  SELECT coalesce(pg_get_userbyid(relowner),'no_existe') INTO v
    FROM pg_class WHERE oid = to_regclass('parcial.' || tabla_exc);
  SELECT count(*) INTO n2 FROM pg_class cl JOIN pg_roles r ON r.oid = cl.relowner
   WHERE cl.relnamespace = 'parcial'::regnamespace AND r.rolname LIKE 'contratista\_%'
     AND cl.relname = 'reporte_' || substr(r.rolname, 13) AND r.rolname <> exc;
  INSERT INTO _firma(linea) VALUES (format('MEDIDA|T1|excontratista=%s|rol_existe=%s|dueno_%s=%s|otros_contratistas_ok=%s',
     exc, n, tabla_exc, coalesce(v,'no_existe'), n2));

  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'auditor_externo') THEN
    SELECT format('login=%s|super=%s', rolcanlogin, rolsuper) INTO v FROM pg_roles WHERE rolname='auditor_externo';
    SELECT string_agg(t || ':' || CASE WHEN to_regclass(t) IS NOT NULL AND has_table_privilege('auditor_externo', t, 'SELECT') THEN 'si' ELSE 'no' END, ',')
      INTO v2 FROM unnest(ARRAY['parcial.pedidos','parcial.eventos']) t;
    v := v || '|lee=' || v2;
    SELECT string_agg(col || ':' || CASE WHEN to_regclass('parcial.pagos') IS NOT NULL
             AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='parcial' AND table_name='pagos' AND column_name=col)
             AND has_column_privilege('auditor_externo','parcial.pagos', col, 'SELECT') THEN 'si' ELSE 'no' END, ',')
      INTO v2 FROM unnest(ARRAY['id_pago','id_pedido','metodo','valor','fecha_pago','documento_cliente','tarjeta_ultimos4']) col;
    v := v || '|pagos=' || v2;
    SELECT count(*) INTO n FROM pg_class cl
     WHERE cl.relnamespace = 'parcial'::regnamespace AND cl.relkind IN ('r','p','v','m')
       AND (has_table_privilege('auditor_externo', cl.oid, 'INSERT')
         OR has_table_privilege('auditor_externo', cl.oid, 'UPDATE')
         OR has_table_privilege('auditor_externo', cl.oid, 'DELETE')
         OR has_table_privilege('auditor_externo', cl.oid, 'TRUNCATE'));
    v := v || '|tablas_con_escritura=' || n;
  ELSE
    v := 'no_existe';
  END IF;
  INSERT INTO _firma(linea) VALUES ('MEDIDA|T1|auditor_externo=' || v);

EXCEPTION WHEN others THEN
  INSERT INTO _firma(linea) VALUES ('ERROR|T1|' || SQLERRM);
END $$;

-- ------------------------------ T2 ------------------------------
DO $$
DECLARE r record;
BEGIN
  IF to_regclass('parcial.pagos') IS NOT NULL THEN
    SELECT count(*) AS total, count(DISTINCT id_pago) AS dist,
           count(*) FILTER (WHERE id_pago BETWEEN 1 AND 120000) AS orig,
           count(*) FILTER (WHERE id_pago > 120000) AS nuevos,
           left(md5(string_agg(id_pago::text || ':' || valor::text, ',' ORDER BY id_pago)), 10) AS huella
      INTO r FROM parcial.pagos;
    INSERT INTO _firma(linea) VALUES (format('MEDIDA|T2|pagos=%s|distintos=%s|originales=%s|nuevos=%s|huella=%s',
                                              r.total, r.dist, r.orig, r.nuevos, r.huella));
  ELSE
    INSERT INTO _firma(linea) VALUES ('MEDIDA|T2|pagos=no_existe');
  END IF;
END $$;

-- ------------------------------ T3 ------------------------------
DO $$
DECLARE
  plan jsonb; v text; seq int; quitadas bigint; buf bigint; t numeric; analizado text;
  t_semilla timestamptz := (SELECT max(momento) FROM parcial_ctl.bitacora WHERE evento = 'semilla');
BEGIN
  IF to_regclass('parcial.v_reporte') IS NULL THEN
    INSERT INTO _firma(linea) VALUES ('MEDIDA|T3|v_reporte=no_existe'); RETURN;
  END IF;
  SELECT string_agg(indexname || '=' || regexp_replace(indexdef, '^.* USING ', ''), ' ; ' ORDER BY indexname) INTO v
    FROM pg_indexes WHERE schemaname='parcial' AND tablename='pedidos';
  EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT * FROM parcial.v_reporte' INTO plan;
  WITH RECURSIVE nodos(nd) AS (
    SELECT plan->0->'Plan'
    UNION ALL
    SELECT h FROM nodos, jsonb_array_elements(coalesce(nd->'Plans','[]'::jsonb)) h)
  SELECT count(*) FILTER (WHERE nd->>'Node Type' = 'Seq Scan' AND nd->>'Relation Name' = 'pedidos'),
         coalesce(sum((nd->>'Rows Removed by Filter')::bigint),0) + coalesce(sum((nd->>'Rows Removed by Index Recheck')::bigint),0)
    INTO seq, quitadas FROM nodos;
  buf := (plan->0->'Plan'->>'Shared Hit Blocks')::bigint + (plan->0->'Plan'->>'Shared Read Blocks')::bigint;
  t   := round((plan->0->>'Execution Time')::numeric, 1);
  SELECT CASE WHEN greatest(last_analyze, last_autoanalyze) > t_semilla THEN 'si' ELSE 'no' END INTO analizado
    FROM pg_stat_user_tables WHERE relid = 'parcial.pedidos'::regclass;
  INSERT INTO _firma(linea) VALUES (format('MEDIDA|T3|seq_scan=%s|filas_descartadas=%s|paginas=%s|ms=%s|analyze_despues_semilla=%s',
       seq, quitadas, buf, t, analizado));
  INSERT INTO _firma(linea) VALUES ('MEDIDA|T3|indices=' || coalesce(v,'ninguno'));
EXCEPTION WHEN others THEN
  INSERT INTO _firma(linea) VALUES ('ERROR|T3|' || SQLERRM);
END $$;

-- ------------------------------ T4 ------------------------------
DO $$
DECLARE
  ref date := (SELECT ref FROM parcial_ctl.bitacora WHERE evento = 'semilla' ORDER BY id DESC LIMIT 1);
  sig text; tipo text; estrategia text; nparts int; ndef int; en_linea bigint := -1; archivo bigint := 0;
  tabla_sig text; fn int; job text := 'sin_pg_cron'; r record; antigua text;
BEGIN
  sig := to_char(ref + interval '1 month', 'YYYY-MM-DD');
  SELECT relkind INTO tipo FROM pg_class WHERE oid = to_regclass('parcial.eventos');
  SELECT partstrat INTO estrategia FROM pg_partitioned_table WHERE partrelid = to_regclass('parcial.eventos');
  SELECT count(*), count(*) FILTER (WHERE pg_get_expr(c.relpartbound, c.oid) = 'DEFAULT'),
         max(c.relname) FILTER (WHERE pg_get_expr(c.relpartbound, c.oid) LIKE '%FROM (''' || sig || '%')
    INTO nparts, ndef, tabla_sig
    FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
   WHERE i.inhparent = to_regclass('parcial.eventos');
  IF to_regclass('parcial.eventos') IS NOT NULL THEN
    EXECUTE 'SELECT count(*) FROM parcial.eventos' INTO en_linea;
  END IF;
  FOR r IN SELECT c.oid::regclass AS t FROM pg_class c
            WHERE c.relnamespace = to_regnamespace('parcial_archivo') AND c.relkind = 'r' LOOP
    EXECUTE format('SELECT %s + count(*) FROM %s', archivo, r.t) INTO archivo;
  END LOOP;
  SELECT min(c.relname) INTO antigua FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
   WHERE i.inhparent = to_regclass('parcial.eventos');
  SELECT count(*) INTO fn FROM pg_proc WHERE proname = 'crear_particion_siguiente'
     AND pronamespace = 'parcial'::regnamespace;
  IF to_regclass('cron.job') IS NOT NULL THEN
    EXECUTE $q$SELECT coalesce(string_agg(jobname || '[' || schedule || ']' || CASE WHEN active THEN '' ELSE '(inactivo)' END, ','), 'ninguno')
               FROM cron.job WHERE command ILIKE '%crear_particion_siguiente%'$q$ INTO job;
  END IF;
  INSERT INTO _firma(linea) VALUES (format('MEDIDA|T4|tipo=%s|estrategia=%s|particiones=%s|default=%s|siguiente(%s)=%s',
     coalesce(tipo,'no_existe'), coalesce(estrategia,'-'), nparts, ndef, left(sig,7), coalesce(tabla_sig,'no')));
  INSERT INTO _firma(linea) VALUES (format('MEDIDA|T4|filas_en_linea=%s|filas_archivo=%s|funcion=%s|job=%s',
     en_linea, archivo, fn, job));
EXCEPTION WHEN others THEN
  INSERT INTO _firma(linea) VALUES ('ERROR|T4|' || SQLERRM);
END $$;

-- ------------------------------ Firma ------------------------------
INSERT INTO _firma(linea)
SELECT format('FIRMA|%s|%s|%s|%s', current_setting('parcial.codigo'),
              (SELECT system_identifier FROM pg_control_system()),
              to_char(clock_timestamp(), 'YYYY-MM-DD HH24:MI:SS'),
              left(md5(current_setting('parcial.codigo') || (SELECT system_identifier FROM pg_control_system())::text
                       || string_agg(linea, '|' ORDER BY n)), 16))
FROM _firma;

\pset tuples_only on
\pset format unaligned
SELECT linea FROM _firma ORDER BY n;
