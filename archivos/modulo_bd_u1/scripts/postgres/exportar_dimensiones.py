import os
import time

import psycopg
import pyarrow as pa
import pyarrow.csv as pacsv
import pyarrow.parquet as pq

DSN = (f"host={os.getenv('PG_HOST', 'postgres')} port={os.getenv('PG_PORT', '5432')} "
       f"dbname={os.getenv('PG_DB', 'tienda')} user={os.getenv('PG_USER', 'estudiante')} "
       f"password={os.getenv('PG_PASSWORD', 'estudiante')}")
SALIDAS = os.getenv("SALIDAS", "/salidas")

TABLAS = {
    "clientes": pa.schema([
        ("id_cliente", pa.int32()),
        ("email", pa.string()),
        ("ciudad", pa.string()),
    ]),
    "productos": pa.schema([
        ("id_producto", pa.int32()),
        ("nombre", pa.string()),
        ("categoria", pa.string()),
        ("precio", pa.decimal128(10, 2)),
    ]),
    "detalle_pedido": pa.schema([
        ("id_pedido", pa.int32()),
        ("id_producto", pa.int32()),
        ("cantidad", pa.int32()),
        ("precio_unitario", pa.decimal128(10, 2)),
    ]),
}


def por_copy(conn, tabla, columnas, esquema, escritor):
    temporal = os.path.join(SALIDAS, f"_{tabla}_copy.csv")
    orden = esquema.names[0]
    with conn.cursor() as cur, open(temporal, "wb") as f:
        with cur.copy(f"COPY (SELECT {columnas} FROM tienda.{tabla} ORDER BY {orden}) "
                      "TO STDOUT WITH (FORMAT csv)") as copia:
            for bloque in copia:
                f.write(bloque)
    total = 0
    lector = pacsv.open_csv(temporal,read_options=pacsv.ReadOptions(column_names=esquema.names, block_size=1 << 20), convert_options=pacsv.ConvertOptions(column_types=esquema))
    for lote in lector:
        escritor.write_batch(lote)
        total += lote.num_rows
    os.remove(temporal)
    return total


def exportar(conn, tabla, esquema):
    columnas = ", ".join(esquema.names)
    destino = os.path.join(SALIDAS, f"{tabla}.parquet")
    print(f"Exportando {tabla} -> {destino}")
    t0 = time.perf_counter()
    with pq.ParquetWriter(destino, esquema) as escritor:
        filas = por_copy(conn, tabla, columnas, esquema, escritor)
    segundos = time.perf_counter() - t0
    print(f"   filas exportadas : {filas:,}".replace(",", "."))
    print(f"   tiempo           : {segundos:.1f} s")
    print(f"   archivo          : {destino}  ({os.path.getsize(destino) / 1e6:.1f} MB)")


def main():
    with psycopg.connect(DSN, autocommit=True) as conn:
        for tabla, esquema in TABLAS.items():
            exportar(conn, tabla, esquema)

if __name__ == "__main__":
    main()