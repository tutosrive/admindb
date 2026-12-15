#!/bin/bash
# Unidad 3 · Práctica 3.5 · Carga la colección tienda.pedidos_xl (300.000 pedidos)
#   docker compose exec mongo1 bash /scripts/cargar_pedidos_xl.sh
exec mongosh --quiet "mongodb://mongo1:27017,mongo2:27017,mongo3:27017/tienda?replicaSet=rs0" /scripts/cargar_pedidos_xl.js
