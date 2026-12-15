-- =====================================================================
-- Unidad 4 - Taller 4.1
-- Crea una partición mensual de tienda.pedidos_p por cada mes que
-- tenga datos en tienda.pedidos.
-- Requisito: la tabla particionada tienda.pedidos_p ya debe existir.
-- Convención de nombres: tienda.pedidos_p_AAAA_MM
-- =====================================================================
DO $$
DECLARE
    mes_inicio date;
    mes_fin    date;
    mes        date;
    nombre     text;
BEGIN
    SELECT date_trunc('month', min(fecha_pedido))::date,
           date_trunc('month', max(fecha_pedido))::date
      INTO mes_inicio, mes_fin
      FROM tienda.pedidos;

    mes := mes_inicio;
    WHILE mes <= mes_fin LOOP
        nombre := 'pedidos_p_' || to_char(mes, 'YYYY_MM');
        EXECUTE format(
            'CREATE TABLE IF NOT EXISTS tienda.%I PARTITION OF tienda.pedidos_p
               FOR VALUES FROM (%L) TO (%L)',
            nombre, mes, (mes + interval '1 month')::date);
        mes := (mes + interval '1 month')::date;
    END LOOP;

    RAISE NOTICE 'Particiones creadas desde % hasta %', mes_inicio, mes_fin;
END
$$;

-- Resumen: cuántas particiones quedaron
SELECT count(*) AS particiones
  FROM pg_inherits
 WHERE inhparent = 'tienda.pedidos_p'::regclass;
