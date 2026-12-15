#!/bin/bash
# Unidad 3 · Consola de MongoDB (mongosh) con las funciones de ayuda ya cargadas.
#
#   docker compose exec mongo1 bash /scripts/consola.sh
#       Se conecta al REPLICA SET: la consola sigue al primario, sea cual sea.
#
#   docker compose exec mongo3 bash /scripts/consola.sh directa
#       Se conecta SOLO al nodo de ese contenedor, aunque sea un secundario,
#       y permite leer de él. Sirve para ver qué datos tiene ese nodo.
if [ "$1" = "directa" ]; then
  exec mongosh --quiet --shell "mongodb://localhost:27017/tienda?directConnection=true&readPreference=secondaryPreferred" /scripts/utiles.js
else
  exec mongosh --quiet --shell "mongodb://mongo1:27017,mongo2:27017,mongo3:27017/tienda?replicaSet=rs0" /scripts/utiles.js
fi
