-- =====================================================================
-- Parcial ABD 2026-2 - Ticket 2: el incidente
-- Uso (SOLO después de haber sacado su respaldo):
--   docker compose exec postgres psql -U estudiante -d tienda -f /sql/p2_incidente.sql
-- Simula el script equivocado de un desarrollador y, después, la
-- operación normal de la tienda, que sigue registrando pagos.
-- Solo se puede ejecutar una vez por semilla.
-- =====================================================================
\set ON_ERROR_STOP on
SET client_min_messages = warning;

DO $$
DECLARE
  c text := (SELECT codigo FROM parcial_ctl.bitacora WHERE evento = 'semilla' ORDER BY id DESC LIMIT 1);
  s text := parcial_ctl.semilla(c);
  p jsonb := parcial_ctl.parametros(c);
  ultima_semilla timestamptz := (SELECT max(momento) FROM parcial_ctl.bitacora WHERE evento = 'semilla');
  n int; base bigint := 120000;
BEGIN
  IF EXISTS (SELECT 1 FROM parcial_ctl.bitacora WHERE evento = 'incidente' AND momento > ultima_semilla) THEN
    RAISE EXCEPTION 'El incidente ya se ejecutó después de la última semilla. No lo repita.';
  END IF;

  -- 1. El script equivocado: debía borrar pagos de prueba y borró pagos reales
  DELETE FROM parcial.pagos
  WHERE metodo = p->>'metodo_incidente'
    AND fecha_pago >= to_date(p->>'mes_incidente','YYYY-MM')
    AND fecha_pago <  to_date(p->>'mes_incidente','YYYY-MM') + interval '1 month';
  GET DIAGNOSTICS n = ROW_COUNT;
  RAISE NOTICE 'Filas afectadas por el script del desarrollador: %', n;

  -- 2. La tienda sigue vendiendo: entran pagos nuevos que NO están en su respaldo
  INSERT INTO parcial.pagos
  SELECT base + i,
         1 + floor(parcial_ctl.u(s,41,i)*400000)::bigint,
         (ARRAY['tarjeta','pse','nequi','efectivo'])[1+floor(parcial_ctl.u(s,42,i)*4)::int],
         round((20000 + parcial_ctl.u(s,43,i)*480000)::numeric, 2),
         date_trunc('minute', localtimestamp) + i * interval '1 second',
         (1000000000 + floor(parcial_ctl.u(s,44,i)*8999999999))::bigint::text,
         NULL
  FROM generate_series(1, (p->>'pagos_nuevos')::int) i;
  RAISE NOTICE 'Pagos nuevos registrados por la tienda después del incidente: %', p->>'pagos_nuevos';

  INSERT INTO parcial_ctl.bitacora (evento, codigo) VALUES ('incidente', c);
END $$;

SELECT count(*) AS pagos_actuales FROM parcial.pagos;
