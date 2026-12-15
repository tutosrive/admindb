\echo PRACTICA 1.1 - SANTIAGO RIVERA MARIN (55296)
\echo Basic queries to determine if there are duplicated registers ... but nothing is duplicated
select nombre, id_cliente, count(*) as clientes_duplicados from staging.clientes group by id_cliente, nombre having count(*) > 1;
select nombre, id_producto, count(*) as productos_duplicados from staging.productos group by nombre, id_producto having count(*) > 1;
select fecha_pedido, id_pedido, count(*) as pedidos_duplicados from staging.pedidos group by fecha_pedido, id_pedido having count(*) > 1;
select fecha_resena, id_resena, count(*) as resenas_duplicadas from staging.resenas group by id_resena, fecha_resena having count(*) > 1;
select id_pedido, id_producto, count(*) as detalle_pedido_duplicados from staging.detalle_pedido group by id_pedido, id_producto having count(*) > 1;
\echo Queries to validate null/empty values where dont will should
select id_cliente, nombre, email, ciudad, fecha_registro from staging.clientes where nombre is null or trim(nombre) = '' or email is null or trim(email) = '' or fecha_registro is null or trim(fecha_registro) = '';
select * from staging.productos where nombre is null or trim(nombre) = '' or categoria is null or trim(categoria) = '' or precio_lista is null or fecha_creacion is null or trim(fecha_creacion) = '';
\echo Note: There is an error on "descuento" because DONT allow null but have an fallback 'DEFAULT' if dont allow null default never apply
select * from staging.pedidos where id_cliente is null or fecha_pedido is null or trim(fecha_pedido) = '' or estado is null or trim(estado) = '' or metodo_pago is null or trim(metodo_pago) = '' or descuento is null;
select * from staging.detalle_pedido where id_pedido is null or id_producto is null or cantidad is null or precio_unitario is null;
select id_resena, id_pedido, id_producto, calificacion, fecha_resena from staging.resenas where id_pedido is null or id_producto is null or calificacion is null or fecha_resena is null or trim(fecha_resena) = '';
\echo Queries to try validate values that cant be converted/casted to expected type
select count(*) as id_cliente_invalidos from staging.clientes where not pg_input_is_valid(id_cliente, 'integer');
select count(*) as fechas_nacimiento_invalidas from staging.clientes where not pg_input_is_valid(fecha_nacimiento, 'date');
select count(*) as fechas_registro_invalidas from staging.clientes where not pg_input_is_valid(fecha_registro, 'date');
select count(*) as id_producto_invalidos from staging.productos where not pg_input_is_valid(id_producto, 'integer');
select count(*) as precio_lista_invalidos from staging.productos where not pg_input_is_valid(precio_lista, 'numeric(12,2)');
select count(*) as fecha_creacion_invalidas from staging.productos where not pg_input_is_valid(fecha_creacion, 'date');
select count(*) as id_pedido_invalidos from staging.pedidos where not pg_input_is_valid(id_pedido, 'integer');
select count(*) as id_cliente_pedidos_invalidos from staging.pedidos where not pg_input_is_valid(id_cliente, 'integer');
select count(*) as fecha_pedido_invalidas from staging.pedidos where not pg_input_is_valid(fecha_pedido, 'integer');
select count(*) as descuentos_invalidos from staging.pedidos where not pg_input_is_valid(descuento, 'numeric(4,3)');
select count(*) as detalle_pedido_cantidades_invalidas from staging.detalle_pedido where not pg_input_is_valid(cantidad, 'integer');
select count(*) as detalle_pedido_precios_unitarios_invalidos from staging.detalle_pedido where not pg_input_is_valid(precio_unitario, 'numeric(12,2)');
select count(*) as resenas_calificaciones_invalidas from staging.resenas where not pg_input_is_valid(calificacion, 'smallint');
select count(*) as fechas_resenas_invalidas from staging.resenas where not pg_input_is_valid(fecha_resena, 'date');
\echo Queries for foreign keys
\echo pedidos → clientes
select id_pedido from staging.pedidos where id_cliente is null or id_cliente not in (select id_cliente from staging.clientes);
\echo detalle_pedido → pedidos
select id_pedido from staging.detalle_pedido where id_pedido not in (select id_pedido from staging.pedidos);
\echo detalle_pedido → productos
select id_producto from staging.detalle_pedido where id_producto not in (select id_producto from staging.productos);
\echo resenas → detalle_pedido
select id_pedido, id_producto from staging.resenas where id_pedido not in (select id_pedido from staging.pedidos) or id_producto not in (select id_producto from staging.productos);
\echo Queries for "clientes"
\echo Bad email check
select nombre, id_cliente from staging.clientes where email !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$';
\echo PK <- Unique
select id_cliente, count(id_cliente) as duplicated from staging.clientes where id_cliente in (select id_cliente from staging.clientes group by id_cliente having count(id_cliente) > 1) or id_cliente is null group by id_cliente;
\echo Queries for "products"
select nombre, id_producto, precio_lista from staging.productos where regexp_replace(precio_lista, '[^0-9,]','','g')::money::numeric <= 0;
\echo FIN PRACTICA 1.1 - SANTIAGO RIVERA MARIN (55296)