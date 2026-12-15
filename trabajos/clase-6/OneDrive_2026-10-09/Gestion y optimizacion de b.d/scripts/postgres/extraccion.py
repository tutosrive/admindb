"""
Unidad 3 · Práctica 3.2 · Tres maneras de extraer 2 millones de pedidos
Copia la tabla tienda.pedidos a un archivo Parquet en la carpeta salidas/.

Uso (desde la carpeta modulo_bd_u3):
    docker compose run --rm python python /scripts/postgres/extraccion.py offset
    docker compose run --rm python python /scripts/postgres/extraccion.py keyset
    docker compose run --rm python python /scripts/postgres/extraccion.py copy

Cada estrategia se ejecuta por separado para que la memoria máxima que
informa el sistema operativo corresponda solo a esa estrategia.

  offset   está completa: úsela como referencia.
  keyset   le falta la consulta: es su tarea (busque la palabra TAREA).
  copy     está completa: léala antes de ejecutarla.

Para cambiar el tamaño de página:  docker compose run --rm -e LOTE=50000 python python ...
"""
import os
import resource
import sys
import time

import psycopg
import pyarrow as pa
import pyarrow.csv as pacsv
import pyarrow.parquet as pq

DSN = (f"host={os.getenv('PG_HOST', 'postgres')} port={os.getenv('PG_PORT', '5432')} "
       f"dbname={os.getenv('PG_DB', 'tienda')} user={os.getenv('PG_USER', 'estudiante')} "
       f"password={os.getenv('PG_PASSWORD', 'estudiante')}")
SALIDAS = os.getenv("SALIDAS", "/salidas")
LOTE = int(os.getenv("LOTE", "10000"))            # filas por página o por lote

COLUMNAS = "id_pedido, id_cliente, fecha_pedido, estado, metodo_pago, descuento"
ESQUEMA = pa.schema([
    ("id_pedido", pa.int32()), ("id_cliente", pa.int32()), ("fecha_pedido", pa.date32()),
    ("estado", pa.string()), ("metodo_pago", pa.string()), ("descuento", pa.decimal128(4, 3)),
])


def a_tabla(filas):
    """Convierte una lista de tuplas de psycopg en una tabla de Arrow."""
    columnas = list(zip(*filas))
    return pa.table([pa.array(c, type=t) for c, t in zip(columnas, ESQUEMA.types)], schema=ESQUEMA)


def por_offset(conn, escritor):
    """Paginación clásica: LIMIT + OFFSET. Cada página obliga a recorrer y descartar las anteriores."""
    total, pagina = 0, 0
    with conn.cursor() as cur:
        while True:
            t0 = time.perf_counter()
            cur.execute(f"SELECT {COLUMNAS} FROM tienda.pedidos ORDER BY id_pedido LIMIT %s OFFSET %s",
                        (LOTE, pagina * LOTE))
            filas = cur.fetchall()
            if not filas:
                break
            escritor.write_table(a_tabla(filas))
            total += len(filas)
            pagina += 1
            if pagina == 1 or pagina % 40 == 0:
                print(f"   página {pagina:>3}: {time.perf_counter() - t0:6.2f} s")
    return total


def por_keyset(conn, escritor):
    """Paginación por llave: se pide 'lo que sigue después del último id que ya tengo'."""
    total, pagina, ultimo = 0, 0, 0
    with conn.cursor() as cur:
        while True:
            t0 = time.perf_counter()
            # ------------------------------------------------------------------
            # TAREA (Paso 2 de la práctica): reemplace la línea "raise" por una
            # consulta que traiga las siguientes LOTE filas DESPUÉS del último
            # id_pedido que ya se extrajo (la variable "ultimo"), ordenadas por
            # id_pedido. No use OFFSET. Guíese por la consulta de por_offset:
            #     cur.execute(f"SELECT {COLUMNAS} FROM tienda.pedidos ... ", (..., ...))
            # ------------------------------------------------------------------
            raise NotImplementedError("Falta escribir la consulta de por_keyset (vea la TAREA en el código)")
            filas = cur.fetchall()
            if not filas:
                break
            escritor.write_table(a_tabla(filas))
            ultimo = filas[-1][0]                     # id_pedido de la última fila recibida
            total += len(filas)
            pagina += 1
            if pagina == 1 or pagina % 40 == 0:
                print(f"   página {pagina:>3}: {time.perf_counter() - t0:6.2f} s")
    return total


def por_copy(conn, escritor):
    """COPY ... TO STDOUT: el servidor envía un flujo continuo en CSV, sin paginar."""
    temporal = os.path.join(SALIDAS, "_pedidos_copy.csv")
    with conn.cursor() as cur, open(temporal, "wb") as f:
        with cur.copy(f"COPY (SELECT {COLUMNAS} FROM tienda.pedidos ORDER BY id_pedido) "
                      "TO STDOUT WITH (FORMAT csv)") as copia:
            for bloque in copia:                      # bloques de unos pocos KB: memoria constante
                f.write(bloque)
    total = 0
    lector = pacsv.open_csv(                           # lectura del CSV por lotes, no completo
        temporal,
        read_options=pacsv.ReadOptions(column_names=ESQUEMA.names, block_size=1 << 20),
        convert_options=pacsv.ConvertOptions(column_types=ESQUEMA))
    for lote in lector:
        escritor.write_batch(lote)
        total += lote.num_rows
    os.remove(temporal)
    return total


ESTRATEGIAS = {"offset": por_offset, "keyset": por_keyset, "copy": por_copy}


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ESTRATEGIAS:
        sys.exit(f"Uso: python {os.path.basename(__file__)} [{' | '.join(ESTRATEGIAS)}]")
    nombre = sys.argv[1]
    destino = os.path.join(SALIDAS, f"pedidos_{nombre}.parquet")
    print(f"Estrategia: {nombre}   (lote de {LOTE:,} filas)".replace(",", "."))

    t0 = time.perf_counter()
    with psycopg.connect(DSN, autocommit=True) as conn, pq.ParquetWriter(destino, ESQUEMA) as escritor:
        filas = ESTRATEGIAS[nombre](conn, escritor)
    segundos = time.perf_counter() - t0

    memoria_mb = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1024      # Linux informa en KB
    tabla = pq.read_table(destino, columns=["id_pedido"])
    suma = pa.compute.sum(tabla["id_pedido"].cast(pa.int64())).as_py()

    print(f"   filas extraídas : {filas:,}".replace(",", "."))
    print(f"   tiempo total    : {segundos:.1f} s")
    print(f"   memoria máxima  : {memoria_mb:.0f} MB")
    print(f"   archivo         : {destino}  ({os.path.getsize(destino) / 1e6:.1f} MB)")
    print(f"   verificación    : suma de id_pedido = {suma}")


if __name__ == "__main__":
    main()
