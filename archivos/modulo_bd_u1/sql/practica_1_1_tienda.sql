\echo Basic queries to determine if there are duplicated registers ... but nothing is duplicated
select nombre, id_cliente, count(*) as clientes_duplicados from tienda.clientes group by id_cliente, nombre having count(*) > 1;
select nombre, id_producto, count(*) as productos_duplicados from tienda.productos group by nombre, id_producto having count(*) > 1;
select fecha_pedido, id_pedido, count(*) as pedidos_duplicados from tienda.pedidos group by fecha_pedido, id_pedido having count(*) > 1;
select fecha_resena, id_resena, count(*) as resenas_duplicadas from tienda.resenas group by  resenas.id_resena, id_resena having count(*) > 1;
select id_pedido, id_producto, count(*) as detalle_pedido_duplicados from tienda.detalle_pedido group by id_pedido, id_producto having count(*) > 1;
\echo Queries to validate null/empty values where dont will should
select id_cliente, nombre, email, ciudad, fecha_registro from tienda.clientes where nombre is null or trim(nombre) = '' or email is null or trim(email) = '' or fecha_registro is null or trim(fecha_registro::text) = '';
select * from tienda.productos where nombre is null or trim(nombre) = '' or categoria is null or trim(categoria) = '' or precio_lista is null or fecha_creacion is null or trim(fecha_creacion::text) = '';
\echo Note: There is an error on "descuento" because DONT allow null but have an fallback 'DEFAULT' if dont allow null default never apply
select * from tienda.pedidos where id_cliente is null or fecha_pedido is null or trim(fecha_pedido::text) = '' or estado is null or trim(estado) = '' or metodo_pago is null or trim(metodo_pago) = '' or descuento is null;
select * from tienda.detalle_pedido where id_pedido is null or id_producto is null or cantidad is null or precio_unitario is null;
select id_resena, id_pedido, id_producto, calificacion, fecha_resena from tienda.resenas where id_pedido is null or id_producto is null or calificacion is null or fecha_resena is null or trim(fecha_resena::text) = '';
\echo Queries for "clientes"
\echo Bad email check
select nombre, id_cliente from tienda.clientes where email !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$';
\echo Email Unique
select nombre, id_cliente, email from tienda.clientes where email in  (select email from tienda.clientes group by email having count(email) > 1);
\echo PK <- Unique
select id_cliente from tienda.clientes where id_cliente in (select id_cliente from tienda.clientes group by id_cliente having count(id_cliente) > 1) or id_cliente is null;
\echo Queries for "products"
select nombre, id_producto from tienda.productos where precio_lista <= 0;