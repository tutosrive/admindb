"""
Parámetros personales de la Unidad 3

Cada estudiante (o pareja) trabaja con valores que dependen de su código.
Ejecútelo al comenzar la sesión, con PostgreSQL encendido y los datos generados:

    docker compose run --rm python python /scripts/mis_parametros.py 1002345678
    docker compose run --rm python python /scripts/mis_parametros.py 1002345678 1009876543    (pareja)

Copie la línea PARAMETROS|... al comienzo de cada entregable.
El docente obtiene los mismos valores ejecutando el script con su código.
"""
import hashlib
import os
import sys
from datetime import date, timedelta

import psycopg

if len(sys.argv) not in (2, 3) or not all(c.isdigit() for c in sys.argv[1:]):
    sys.exit("Uso: python /scripts/mis_parametros.py CODIGO [CODIGO_DE_LA_PAREJA]")
CLAVE = "-".join(sorted(sys.argv[1:]))


def numero(campo, n):
    """Entero entre 0 y n-1 que depende solo del código y del campo."""
    h = hashlib.sha256(f"U3:{CLAVE}:{campo}".encode()).digest()
    return int.from_bytes(h[:8], "big") % n


conn = psycopg.connect(host=os.getenv("PG_HOST", "postgres"), port=os.getenv("PG_PORT", "5432"),
                       dbname="tienda", user="estudiante", password="estudiante")
with conn, conn.cursor() as cur:
    # C1: un cliente con al menos 3 pedidos desde octubre de 2025
    cur.execute("""SELECT id_cliente FROM tienda.pedidos
                   WHERE fecha_pedido >= DATE '2025-10-01' AND id_cliente <= 5000
                   GROUP BY id_cliente HAVING count(*) >= 3 ORDER BY id_cliente""")
    candidatos = [f[0] for f in cur.fetchall()]
    cliente_c1 = candidatos[numero("c1", len(candidatos))]
    # C4: un cliente con correo
    cur.execute("""SELECT id_cliente, lower(email) FROM tienda.clientes
                   WHERE email IS NOT NULL AND id_cliente BETWEEN 1000 AND 199999 ORDER BY id_cliente""")
    correos = cur.fetchall()
    cliente_c4, correo_c4 = correos[numero("c4", len(correos))]

CIUDADES = ["Bogotá", "Medellín", "Cali", "Barranquilla", "Manizales", "Pereira", "Bucaramanga", "Cartagena"]
ciudad = CIUDADES[numero("ciudad", len(CIUDADES))]
total_minimo = [300000, 400000, 500000, 600000][numero("total", 4)]
tipo = ["compra", "agregar_favoritos", "agregar_carrito", "ver_resenas"][numero("tipo", 4)]
dia = date(2025, 12, 1) + timedelta(days=numero("dia", 31))

print(f"Parámetros personales de la Unidad 3 para {CLAVE}\n")
print(f"  3.1  C1: use el cliente {cliente_c1} en lugar del cliente 3")
print(f"  3.1  C4: busque el correo '{correo_c4}' (cliente {cliente_c4})")
print(f"  3.5  MongoDB: ciudad '{ciudad}' y total mayor o igual a {total_minimo}")
print(f"  3.5  Cassandra: eventos de tipo '{tipo}' del {dia.isoformat()}")
print("\nCopie esta línea al comienzo de cada entregable:")
print(f"PARAMETROS|U3|{CLAVE}|c1={cliente_c1}|c4={cliente_c4}|ciudad={ciudad}|total={total_minimo}|tipo={tipo}|dia={dia}")
