-- =====================================================================
-- Unidad 4 - Taller 4.3
-- Política de retención: archiva y elimina las particiones de
-- tienda.pedidos_p que tengan más de p_meses meses de antigüedad.
--
-- Para cada partición vieja:
--   1. La desconecta de la tabla (DETACH PARTITION).
--   2. Exporta sus filas a /tmp/archivo_<nombre>.csv dentro del
--      contenedor (en producción iría a un almacenamiento de objetos).
--   3. Vuelve a leer el archivo y comprueba que tiene las mismas filas
--      que la tabla. Si no coinciden, se detiene sin borrar nada.
--   4. Elimina la tabla (DROP TABLE).
-- Devuelve una fila por partición procesada.
--
-- Usa la convención de nombres pedidos_p_AAAA_MM para saber el mes
-- de cada partición. La partición DEFAULT nunca se toca.
-- =====================================================================
CREATE OR REPLACE FUNCTION tienda.aplicar_retencion(p_meses int)
RETURNS TABLE (particion text, filas bigint, archivo text)
LANGUAGE plpgsql
AS $$
DECLARE
    v_corte   date := (date_trunc('month', current_date)
                       - make_interval(months => p_meses))::date;
    v_tabla   text;
    v_filas   bigint;
    v_lineas  bigint;
    v_archivo text;
BEGIN
    FOR v_tabla IN
        SELECT c.relname
          FROM pg_inherits i
          JOIN pg_class c ON c.oid = i.inhrelid
         WHERE i.inhparent = 'tienda.pedidos_p'::regclass
           AND c.relname ~ '^pedidos_p_[0-9]{4}_[0-9]{2}$'
           AND to_date(right(c.relname, 7), 'YYYY_MM') < v_corte
         ORDER BY c.relname
    LOOP
        v_archivo := '/tmp/archivo_' || v_tabla || '.csv';

        EXECUTE format('ALTER TABLE tienda.pedidos_p DETACH PARTITION tienda.%I', v_tabla);
        EXECUTE format('SELECT count(*) FROM tienda.%I', v_tabla) INTO v_filas;
        EXECUTE format('COPY tienda.%I TO %L WITH (FORMAT csv, HEADER)', v_tabla, v_archivo);

        -- Verificación: volver a leer el archivo en una tabla temporal y
        -- contar sus filas. Si el archivo está dañado, COPY falla aquí.
        EXECUTE format('CREATE TEMP TABLE _verificacion (LIKE tienda.%I)', v_tabla);
        EXECUTE format('COPY _verificacion FROM %L WITH (FORMAT csv, HEADER)', v_archivo);
        SELECT count(*) INTO v_lineas FROM _verificacion;
        DROP TABLE _verificacion;

        IF v_lineas <> v_filas THEN
            RAISE EXCEPTION 'El archivo % tiene % filas y la tabla % tiene %; no se borra',
                            v_archivo, v_lineas, v_tabla, v_filas;
        END IF;

        EXECUTE format('DROP TABLE tienda.%I', v_tabla);

        particion := v_tabla;
        filas     := v_filas;
        archivo   := v_archivo;
        RETURN NEXT;
    END LOOP;
END
$$;
