-- =====================================================================
-- Firma de ejecución
--
-- Produce una línea que identifica la base de datos donde se ejecutó.
-- Cada contenedor de PostgreSQL tiene un identificador único, creado al
-- inicializarse: una entrega copiada lleva el identificador de otra base.
--
-- Ejecutar al terminar cada práctica, con su código (o los dos de la pareja, unidos con guion):
--   docker compose exec postgres psql -U estudiante -d tienda -v codigo=1002345678 -f /sql/firma.sql
-- Copie la línea FIRMA|... al final de cada entregable.
-- =====================================================================
\if :{?codigo}
\else
  \echo 'Falta su código. Ejecute:  ... psql -U estudiante -d tienda -v codigo=SU_CODIGO -f /sql/firma.sql'
  \quit
\endif
\set QUIET on
\pset tuples_only on
\pset format unaligned
SELECT 'FIRMA|' || :'codigo'
       || '|base=' || s.system_identifier
       || '|iniciada=' || to_char(pg_postmaster_start_time(), 'YYYY-MM-DD HH24:MI')
       || '|fecha=' || to_char(now(), 'YYYY-MM-DD HH24:MI')
       || '|verificacion=' || left(md5(:'codigo' || '|' || s.system_identifier || '|TiendaCafé'), 10)
FROM pg_control_system() AS s;
