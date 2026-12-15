-- =====================================================================
-- Unidad 4 - Firma del taller
-- Uso:
--   docker compose exec postgres psql -U estudiante -d tienda -v codigo=SU_CODIGO -f /sql/4_firma.sql
-- En pareja: los dos códigos en orden ascendente unidos por guion.
-- La firma depende de su código, de las particiones que quedaron
-- en tienda.pedidos_p y de los jobs programados en pg_cron.
-- Puede ejecutarse en cualquier momento del taller.
-- =====================================================================
\pset tuples_only on
\pset format unaligned

SELECT 'PARAMETROS|' || :'codigo'
       || '|meses_retencion=' || (24 + (right(split_part(:'codigo', '-', 1), 1)::int % 5));

SELECT to_regclass('cron.job') IS NOT NULL AS hay_cron \gset

\if :hay_cron
SELECT coalesce(string_agg(jobname || '=' || schedule || '=' || command, ';' ORDER BY jobname),
                'sin-jobs') AS jobs_txt,
       count(*) AS jobs_n
  FROM cron.job \gset
\else
SELECT 'sin-jobs' AS jobs_txt, 0 AS jobs_n \gset
\endif

SELECT 'FIRMA|' || :'codigo' || '|' || md5(
         :'codigo' || '#' ||
         coalesce((SELECT string_agg(relid::regclass::text, ',' ORDER BY relid::regclass::text)
                     FROM pg_partition_tree(to_regclass('tienda.pedidos_p')) WHERE isleaf),
                  'sin-particiones') || '#' ||
         :'jobs_txt')
       || '|particiones=' || (SELECT count(*) FROM pg_partition_tree(to_regclass('tienda.pedidos_p')) WHERE isleaf)
       || '|jobs=' || :'jobs_n';

\pset tuples_only off
\pset format aligned
