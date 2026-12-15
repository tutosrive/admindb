-- =====================================================================
-- Parcial ABD 2026-2 - Funciones de control (no modificar)
-- Las usa p0_semilla.sql y el script de verificación del profesor.
-- Todos los valores salen de un hash del código: el mismo código
-- produce siempre los mismos datos, en cualquier equipo.
-- =====================================================================
SET client_min_messages = warning;
CREATE SCHEMA IF NOT EXISTS parcial_ctl;

-- Número pseudoaleatorio en [0,1) determinado por (semilla, k, i)
CREATE OR REPLACE FUNCTION parcial_ctl.u(s text, k int, i bigint)
RETURNS double precision LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
  SELECT ('x' || substr(md5(s || ':' || k || ':' || i), 1, 8))::bit(32)::bigint / 4294967296.0
$$;

CREATE OR REPLACE FUNCTION parcial_ctl.semilla(codigo text)
RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT md5('ABD-2026-2|' || btrim(codigo))
$$;

-- Parámetros personales del estudiante
CREATE OR REPLACE FUNCTION parcial_ctl.parametros(codigo text)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
  s text := parcial_ctl.semilla(codigo);
  ciudades text[] := ARRAY['Manizales','Pereira','Armenia','Medellin','Cali',
                           'Bogota','Ibague','Bucaramanga','Cartagena','Pasto'];
  estados  text[] := ARRAY['en_transito','devuelto','pendiente_pago'];
  roles    text[] := ARRAY['app_reportes','app_ventas','app_logistica','app_soporte'];
  contrat  text[] := ARRAY['contratista_ana','contratista_luis','contratista_marta','contratista_jorge'];
  metodos  text[] := ARRAY['tarjeta','pse','nequi','efectivo'];
  v_ini date := (DATE '2025-01-01' + make_interval(months => floor(parcial_ctl.u(s,1003,0)*14)::int))::date;
  inc_mes date := (DATE '2025-01-01' + make_interval(months => floor(parcial_ctl.u(s,1007,0)*18)::int))::date;
BEGIN
  RETURN jsonb_build_object(
    'codigo',          btrim(codigo),
    'ciudad',          ciudades[1 + floor(parcial_ctl.u(s,1001,0)*10)::int],
    'estado',          estados[1 + floor(parcial_ctl.u(s,1002,0)*3)::int],
    'ventana_ini',     v_ini,
    'ventana_fin',     (v_ini + interval '3 months')::date,
    'rol_excedido',    roles[1 + floor(parcial_ctl.u(s,1004,0)*4)::int],
    'excontratista',   contrat[1 + floor(parcial_ctl.u(s,1005,0)*4)::int],
    'metodo_incidente',metodos[1 + floor(parcial_ctl.u(s,1006,0)*4)::int],
    'mes_incidente',   to_char(inc_mes, 'YYYY-MM'),
    'pagos_nuevos',    150 + floor(parcial_ctl.u(s,1008,0)*250)::int,
    'retencion_meses', 12 + floor(parcial_ctl.u(s,1009,0)*7)::int,
    'meses_eventos',   24 + floor(parcial_ctl.u(s,1010,0)*9)::int,
    'mongo_n',         40 + floor(parcial_ctl.u(s,1011,0)*51)::int,
    'mongo_m',         10 + floor(parcial_ctl.u(s,1012,0)*21)::int,
    'hora_incidente',  lpad((8 + floor(parcial_ctl.u(s,1013,0)*10))::int::text, 2, '0') || ':' ||
                       lpad(floor(parcial_ctl.u(s,1014,0)*60)::int::text, 2, '0')
  );
END $$;

-- Línea PARAMETROS que el estudiante copia al inicio del entregable
CREATE OR REPLACE FUNCTION parcial_ctl.linea_parametros(codigo text, ref date)
RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT format('PARAMETROS|%s|ref=%s|ciudad=%s|estado=%s|ventana=%s..%s|rol_excedido=%s|excontratista=%s|incidente=%s,%s,%s|pagos_nuevos=%s|retencion=%s|mongo=%s+%s',
         p->>'codigo', to_char(ref,'YYYY-MM'), p->>'ciudad', p->>'estado', p->>'ventana_ini', p->>'ventana_fin',
         p->>'rol_excedido', p->>'excontratista', p->>'metodo_incidente', p->>'mes_incidente', p->>'hora_incidente',
         p->>'pagos_nuevos', p->>'retencion_meses', p->>'mongo_n', p->>'mongo_m')
  FROM (SELECT parcial_ctl.parametros(codigo) AS p) x
$$;

-- Genera los datos del caso en el esquema indicado.
-- ref = primer día del mes de referencia (el mes del parcial).
CREATE OR REPLACE FUNCTION parcial_ctl.generar(codigo text, ref date, esq text DEFAULT 'parcial')
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  s text := parcial_ctl.semilla(codigo);
  p jsonb := parcial_ctl.parametros(codigo);
  ev_ini timestamptz;
  ev_span double precision;
  ev_n int;
BEGIN
  EXECUTE format('DROP SCHEMA IF EXISTS %I CASCADE', esq);
  EXECUTE format('CREATE SCHEMA %I', esq);

  -- ---------------- pedidos (400.000 + 60.000 tardíos) ----------------
  EXECUTE format($f$
    CREATE TABLE %1$I.pedidos (
      id_pedido     bigint PRIMARY KEY,
      id_cliente    int    NOT NULL,
      ciudad_envio  text   NOT NULL,
      estado        text   NOT NULL,
      fecha_pedido  date   NOT NULL,
      total         numeric(12,2) NOT NULL
    ) WITH (autovacuum_enabled = false)$f$, esq);

  EXECUTE format($f$
    INSERT INTO %1$I.pedidos
    SELECT i,
           1 + floor(parcial_ctl.u(%2$L,1,i)*50000)::int,
           CASE WHEN parcial_ctl.u(%2$L,3,i) < 0.60 THEN c
                WHEN parcial_ctl.u(%2$L,3,i) < 0.85 THEN upper(c)
                ELSE lower(c) END,
           CASE WHEN e < 0.015 THEN 'en_transito'
                WHEN e < 0.045 THEN 'devuelto'
                WHEN e < 0.085 THEN 'pendiente_pago'
                WHEN e < 0.130 THEN 'cancelado'
                ELSE 'entregado' END,
           DATE '2024-11-01' + floor(parcial_ctl.u(%2$L,5,i)*730)::int,
           round((20000 + parcial_ctl.u(%2$L,6,i)*480000)::numeric, 2)
    FROM (SELECT i,
                 (ARRAY['Manizales','Pereira','Armenia','Medellin','Cali','Bogota',
                        'Ibague','Bucaramanga','Cartagena','Pasto'])
                   [1 + floor(power(parcial_ctl.u(%2$L,2,i),1.3)*10)::int] AS c,
                 parcial_ctl.u(%2$L,4,i) AS e
          FROM generate_series(1,400000) i) x$f$, esq, s);

  -- Estadísticas tomadas ANTES de la carga tardía (quedan desactualizadas)
  EXECUTE format('ANALYZE %I.pedidos', esq);

  EXECUTE format($f$
    INSERT INTO %1$I.pedidos
    SELECT i,
           1 + floor(parcial_ctl.u(%2$L,11,i)*50000)::int,
           CASE WHEN parcial_ctl.u(%2$L,13,i) < 0.5 THEN %3$L ELSE upper(%3$L) END,
           CASE WHEN parcial_ctl.u(%2$L,14,i) < 0.10 THEN %4$L ELSE 'entregado' END,
           %5$L::date + floor(parcial_ctl.u(%2$L,15,i)*(%6$L::date - %5$L::date))::int,
           round((20000 + parcial_ctl.u(%2$L,16,i)*480000)::numeric, 2)
    FROM generate_series(400001,460000) i$f$,
    esq, s, p->>'ciudad', p->>'estado', p->>'ventana_ini', p->>'ventana_fin');

  -- Vista del reporte lento (no se puede modificar: así la usa la aplicación)
  EXECUTE format($f$
    CREATE VIEW %1$I.v_reporte AS
    SELECT id_pedido, id_cliente, fecha_pedido, total
    FROM %1$I.pedidos
    WHERE estado = %2$L
      AND lower(ciudad_envio) = lower(%3$L)
      AND fecha_pedido >= %4$L::date AND fecha_pedido < %5$L::date
    ORDER BY fecha_pedido$f$,
    esq, p->>'estado', p->>'ciudad', p->>'ventana_ini', p->>'ventana_fin');

  -- ---------------- pagos (120.000) ----------------
  EXECUTE format($f$
    CREATE TABLE %1$I.pagos (
      id_pago            bigint PRIMARY KEY,
      id_pedido          bigint NOT NULL,
      metodo             text   NOT NULL,
      valor              numeric(12,2) NOT NULL,
      fecha_pago         timestamp NOT NULL,
      documento_cliente  text   NOT NULL,
      tarjeta_ultimos4   text
    )$f$, esq);
  EXECUTE format($f$
    INSERT INTO %1$I.pagos
    SELECT i,
           1 + floor(parcial_ctl.u(%2$L,21,i)*400000)::bigint,
           m,
           round((20000 + parcial_ctl.u(%2$L,23,i)*480000)::numeric, 2),
           TIMESTAMP '2025-01-01' + parcial_ctl.u(%2$L,24,i) * interval '670 days',
           (1000000000 + floor(parcial_ctl.u(%2$L,25,i)*8999999999))::bigint::text,
           CASE WHEN m = 'tarjeta' THEN lpad(floor(parcial_ctl.u(%2$L,26,i)*10000)::int::text,4,'0') END
    FROM (SELECT i, (ARRAY['tarjeta','pse','nequi','efectivo'])[1+floor(parcial_ctl.u(%2$L,22,i)*4)::int] AS m
          FROM generate_series(1,120000) i) x$f$, esq, s);

  -- ---------------- eventos de la aplicación ----------------
  ev_ini  := (ref - make_interval(months => (p->>'meses_eventos')::int))::timestamptz;
  ev_span := extract(epoch FROM ((ref + 27)::timestamptz - ev_ini));
  ev_n    := 10000 * (p->>'meses_eventos')::int;
  EXECUTE format($f$
    CREATE TABLE %1$I.eventos (
      id_evento    bigint PRIMARY KEY,
      fecha_evento timestamptz NOT NULL,
      tipo         text NOT NULL,
      id_cliente   int,
      detalle      text
    )$f$, esq);
  EXECUTE format($f$
    INSERT INTO %1$I.eventos
    SELECT i,
           %3$L::timestamptz + parcial_ctl.u(%2$L,31,i) * %4$s * interval '1 second',
           (ARRAY['login','busqueda','carrito','pago','error'])[1+floor(parcial_ctl.u(%2$L,32,i)*5)::int],
           1 + floor(parcial_ctl.u(%2$L,33,i)*50000)::int,
           'sesion ' || substr(md5(%2$L || i), 1, 12)
    FROM generate_series(1,%5$s) i
    ORDER BY 2$f$, esq, s, ev_ini, ev_span, ev_n);
  EXECUTE format('CREATE INDEX ON %I.eventos (fecha_evento)', esq);
END $$;

-- Valores esperados para calificar (los usa el profesor)
CREATE OR REPLACE FUNCTION parcial_ctl.esperados(codigo text, ref date)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  s text := parcial_ctl.semilla(codigo);
  p jsonb := parcial_ctl.parametros(codigo);
  ev_ini timestamptz := (ref - make_interval(months => (p->>'meses_eventos')::int))::timestamptz;
  ev_span double precision := extract(epoch FROM ((ref + 27)::timestamptz - ev_ini));
  ev_n int := 10000 * (p->>'meses_eventos')::int;
  corte timestamptz := (ref - make_interval(months => (p->>'retencion_meses')::int))::timestamptz;
  inc_ini timestamp := to_date(p->>'mes_incidente','YYYY-MM');
  borrados int; archivados int;
BEGIN
  SELECT count(*) INTO borrados
  FROM generate_series(1,120000) i
  WHERE (ARRAY['tarjeta','pse','nequi','efectivo'])[1+floor(parcial_ctl.u(s,22,i)*4)::int] = p->>'metodo_incidente'
    AND TIMESTAMP '2025-01-01' + parcial_ctl.u(s,24,i) * interval '670 days' >= inc_ini
    AND TIMESTAMP '2025-01-01' + parcial_ctl.u(s,24,i) * interval '670 days' <  inc_ini + interval '1 month';

  SELECT count(*) INTO archivados
  FROM generate_series(1,ev_n) i
  WHERE ev_ini + parcial_ctl.u(s,31,i) * ev_span * interval '1 second' < corte;

  RETURN jsonb_build_object(
    'pagos_borrados_incidente', borrados,
    'pagos_final', 120000 + (p->>'pagos_nuevos')::int,
    'eventos_total', ev_n,
    'eventos_archivados', archivados,
    'eventos_en_linea', ev_n - archivados,
    'corte_retencion', to_char(corte,'YYYY-MM-DD'),
    'particion_siguiente', to_char(ref + interval '1 month','YYYY-MM'),
    'mongo_total', (p->>'mongo_n')::int + (p->>'mongo_m')::int);
END $$;

CREATE TABLE IF NOT EXISTS parcial_ctl.bitacora (
  id      serial PRIMARY KEY,
  evento  text NOT NULL,
  codigo  text,
  ref     date,
  momento timestamptz NOT NULL DEFAULT clock_timestamp()
);
