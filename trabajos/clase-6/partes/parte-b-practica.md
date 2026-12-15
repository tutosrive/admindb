# Parte B. Práctica

Abra la consola de PostgreSQL y ejecute cada paso. Responda la pregunta antes de
pasar al siguiente.
docker compose exec postgres psql -U estudiante -d tienda

## Paso 1. Una tabla pequeña. productos tiene 88 filas y una llave primaria, que es un
índice.

`EXPLAIN SELECT * FROM tienda.productos WHERE id_producto = 7;`

- ¿Usó el índice? ¿Por qué cree que tomó esa decisión?: R/ No uso el indice debido a que escaneo toda la tabla tal como se muestra en el resultado de ejecucion, donde se dice que hizo un 'Seq Scan', lo cual significa que escanea toda la tabla SIN EL USO de indices. Creo que tomo la decision de no usar indices debido al ID tan cercano que se uso, creo que 'tomo en cuenta' la distancia tan corta y debido a esto entendio que con o sin el uso del indice el tiempo de respuesta es el mismo.

## Paso 2. Una tabla grande, por su llave primaria.

`EXPLAIN SELECT * FROM tienda.pedidos WHERE id_pedido = 1234567;`
- Compare la operación y el costo con los del paso 1: Debido a que se uso un ID incriblemente mayor al de la primer ejecucion Postgres "tomo" la decicion de usar ahora si los indices porque ya la distancia entre el primer ID y el requerido es muy grande. Incluso usando los indices los tiempos estimados de respuesta son considerables debido a esto, si no se tuviesen indices, la primer consulta no tendria problemas, pero esta segunda consulta tomaria bastante tiempo en ejecutar.

## Paso 3. La misma tabla, por una columna sin índice.

`EXPLAIN SELECT * FROM tienda.pedidos WHERE id_cliente = 48211;`
- ¿Cuántas veces más costoso es este plan que el del paso 2?: Esta consulta es 'casi' 5 veces mayor en costo a la consulta 2 (`EXPLAIN SELECT * FROM tienda.pedidos WHERE id_pedido = 1234567;`) debido que la columna `id_cliente` no hace parte de las primary key de la tabla de pedidos; aunque ya existe un indice para `id_cliente` este existe en una tabla fuera de pedidos, por tanto y debido a que la consulta se ejecuta sobre la tabla `pedidos` postgres debe inspeccionar regstro por registro hasta encontrar el `id_cliente` solicitado, en cambio la consulta 2 al ser justamente sobre pedidos, su indice es 100% usable.

## Paso 4. Del plan a la realidad. EXPLAIN solo estima. EXPLAIN ANALYZE ejecuta la consulta y muestra lo que ocurrió.

`EXPLAIN ANALYZE SELECT * FROM tienda.pedidos WHERE id_cliente = 48211;`
- Anote el Execution Time. ¿Cuántas filas estimó, cuántas encontró y cuántas descartó?: 
	- Execution Time: 328.081 ms
	- Filas estimadas: 13
	- Filas encontradas: 11
	- Filas descartadas: 1999989

## Paso 5. Cuánto leyó.
La opción BUFFERS cuenta las páginas de 8 kB que se leyeron: hit si ya estaban en la memoria de PostgreSQL, read si hubo que pedirlas al sistema operativo.
- `EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM tienda.pedidos WHERE id_cliente = 48211;`
- `SELECT pg_size_pretty(pg_relation_size('tienda.pedidos')) AS tamano_tabla, pg_relation_size('tienda.pedidos') / 8192 AS paginas;`
Sume hit y read. ¿Qué parte de la tabla leyó para devolver 11 filas?: NO SE

#######################################

tienda=# EXPLAIN ANALYZE SELECT * FROM tienda.pedidos WHERE id_cliente = 48211;
                                                QUERY PLAN                                                
----------------------------------------------------------------------------------------------------------
 Seq Scan on pedidos  (cost=0.00..41902.00 rows=13 width=35) (actual time=0.570..328.029 rows=11 loops=1)
   Filter: (id_cliente = 48211)
   Rows Removed by Filter: 1999989
 Planning Time: 0.142 ms
 Execution Time: 328.081 ms
(5 rows)

tienda=# EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM tienda.pedidos WHERE id_cliente = 48211;
                                                QUERY PLAN                                                
----------------------------------------------------------------------------------------------------------
 Seq Scan on pedidos  (cost=0.00..41902.00 rows=13 width=35) (actual time=1.791..320.137 rows=11 loops=1)
   Filter: (id_cliente = 48211)
   Rows Removed by Filter: 1999989
   Buffers: shared hit=328 read=16574
 Planning Time: 0.197 ms
 Execution Time: 320.187 ms
(6 rows)

tienda=# SELECT pg_size_pretty(pg_relation_size('tienda.pedidos')) AS tamano_tabla, pg_relation_size('tienda.pedidos') / 8192 AS paginas;
 tamano_tabla | paginas 
--------------+---------
 132 MB       |   16902
(1 row)

##################################################

## Paso 6. Su primer índice.
`CREATE INDEX ix_pedidos_cliente ON tienda.pedidos (id_cliente);`
`EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM tienda.pedidos WHERE id_cliente = 48211;`
`SELECT pg_size_pretty(pg_relation_size('tienda.ix_pedidos_cliente')) AS tamano_indice;`
Anote el nuevo tiempo y las páginas leídas. ¿Cuántas veces más rápida quedó la consulta? ¿Cuánto espacio costó?

########################################

tienda=# CREATE INDEX ix_pedidos_cliente ON tienda.pedidos (id_cliente);
CREATE INDEX
tienda=# EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM tienda.pedidos WHERE id_cliente = 48211;
                                                         QUERY PLAN                                                          
-----------------------------------------------------------------------------------------------------------------------------
 Bitmap Heap Scan on pedidos  (cost=4.53..55.61 rows=13 width=35) (actual time=0.067..0.233 rows=11 loops=1)
   Recheck Cond: (id_cliente = 48211)
   Heap Blocks: exact=11
   Buffers: shared read=14
   ->  Bitmap Index Scan on ix_pedidos_cliente  (cost=0.00..4.53 rows=13 width=0) (actual time=0.045..0.046 rows=11 loops=1)
         Index Cond: (id_cliente = 48211)
         Buffers: shared read=3
 Planning:
   Buffers: shared hit=16 read=1
 Planning Time: 0.359 ms
 Execution Time: 0.267 ms
(11 rows)

tienda=# SELECT pg_size_pretty(pg_relation_size('tienda.ix_pedidos_cliente')) AS tamano_indice;
 tamano_indice 
---------------
 18 MB
(1 row)
######################################

## Paso 7. Una precaución.
`EXPLAIN ANALYZE` ejecuta la sentencia de verdad, también si es un UPDATE o un DELETE. Para medir una sentencia que modifica atos, envuélvala en una transacción y deshaga los cambios:
```BEGIN;
EXPLAIN ANALYZE UPDATE tienda.pedidos SET descuento = 0.10 WHERE id_cliente = 48211;
ROLLBACK;
```

########################

tienda=# BEGIN;
EXPLAIN ANALYZE UPDATE tienda.pedidos SET descuento = 0.10 WHERE id_cliente = 48211;
ROLLBACK;
BEGIN
                                                            QUERY PLAN                                                             
-----------------------------------------------------------------------------------------------------------------------------------
 Update on pedidos  (cost=4.53..55.61 rows=0 width=0) (actual time=2.597..2.600 rows=0 loops=1)
   ->  Bitmap Heap Scan on pedidos  (cost=4.53..55.61 rows=13 width=18) (actual time=0.070..0.114 rows=11 loops=1)
         Recheck Cond: (id_cliente = 48211)
         Heap Blocks: exact=11
         ->  Bitmap Index Scan on ix_pedidos_cliente  (cost=0.00..4.53 rows=13 width=0) (actual time=0.040..0.042 rows=11 loops=1)
               Index Cond: (id_cliente = 48211)
 Planning Time: 0.327 ms
 Execution Time: 5.475 ms
(8 rows)

ROLLBACK
############################

## Paso 8. Deje la tabla como estaba.
La Práctica 3.1 empieza sin índices.
`DROP INDEX tienda.ix_pedidos_cliente;`