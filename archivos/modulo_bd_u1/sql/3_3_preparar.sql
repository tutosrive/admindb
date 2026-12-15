-- =====================================================================
-- Unidad 3 · Práctica 3.3 · Punto de partida de los escenarios
-- Deja 10 unidades de los productos 1 y 2. Ejecútelo antes de cada
-- escenario para empezar siempre desde el mismo estado:
--   \i /sql/3_3_preparar.sql        (desde psql)
-- =====================================================================
UPDATE tienda.inventario SET existencias = 10 WHERE id_producto IN (1, 2);

SELECT i.id_producto, p.nombre, i.existencias
FROM tienda.inventario i
JOIN tienda.productos p USING (id_producto)
WHERE i.id_producto IN (1, 2)
ORDER BY i.id_producto;
