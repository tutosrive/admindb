"""
Unidad 3 · Práctica 3.4 · Una aplicación que escribe sin parar en el replica set

Registra un documento cada medio segundo en tienda.bitacora_failover y
muestra, por cada intento, si MongoDB lo confirmó, cuánto tardó y cuál nodo
es el primario en ese momento. Déjelo corriendo y apague el primario desde
otra terminal para ver qué le pasa a la aplicación.

Uso (desde la carpeta modulo_bd_u3):
    docker compose run --rm python python /scripts/mongo/escritor.py
    docker compose run --rm python python /scripts/mongo/escritor.py --sin-reintentos

Se detiene solo a los 120 segundos o con Ctrl + C. Al terminar compara las
escrituras confirmadas con los documentos que quedaron en la base.

    (sin opciones)     el controlador reintenta por su cuenta cada escritura que falla
                       por un cambio de primario (retryWrites, el valor por defecto)
    --sin-reintentos   la escritura falla de inmediato y el error llega a la aplicación
    --segundos N       duración de la prueba (120 si no se indica)
"""
import argparse
import datetime
import os
import time

from pymongo import MongoClient
from pymongo.errors import PyMongoError

URI = os.getenv("MONGO_URI", "mongodb://mongo1:27017,mongo2:27017,mongo3:27017/?replicaSet=rs0")


def hora():
    return datetime.datetime.now().strftime("%H:%M:%S")


def main():
    opciones = argparse.ArgumentParser(description="Escribe sin parar en el replica set")
    opciones.add_argument("--sin-reintentos", action="store_true")
    opciones.add_argument("--segundos", type=int, default=120)
    args = opciones.parse_args()

    cliente = MongoClient(
        URI,
        w="majority",                                   # confirmar cuando la mayoría lo tenga
        retryWrites=not args.sin_reintentos,
        serverSelectionTimeoutMS=2000 if args.sin_reintentos else 30000,
    )
    coleccion = cliente.tienda.bitacora_failover
    try:
        coleccion.drop()
    except PyMongoError as error:
        raise SystemExit(f"No hay un primario disponible ({type(error).__name__}). "
                         "¿Están encendidos los tres nodos y ejecutó iniciar_replica.js?")

    print(f"Escrituras con w=majority, {'SIN' if args.sin_reintentos else 'con'} reintentos automáticos. "
          f"Duración: {args.segundos} s (Ctrl + C para terminar antes).\n")
    n = confirmadas = fallidas = 0
    fin = time.monotonic() + args.segundos
    try:
        while time.monotonic() < fin:
            n += 1
            t0 = time.perf_counter()
            try:
                coleccion.insert_one({"_id": n, "hora": datetime.datetime.now(datetime.timezone.utc)})
                confirmadas += 1
                resultado = "confirmada"
            except PyMongoError as error:
                fallidas += 1
                resultado = f"ERROR: {type(error).__name__}"
            milisegundos = (time.perf_counter() - t0) * 1000
            primario = cliente.primary
            print(f"{hora()}  escritura {n:>4}  {resultado:<36} {milisegundos:>7.0f} ms   "
                  f"primario: {primario[0] if primario else '(ninguno)'}")
            time.sleep(0.5)
    except KeyboardInterrupt:
        print("\nInterrumpido.")

    print("\nResumen")
    print(f"   intentos                 : {n}")
    print(f"   confirmadas por MongoDB  : {confirmadas}")
    print(f"   con error                : {fallidas}")
    try:
        en_base = coleccion.count_documents({})
        print(f"   documentos en la base    : {en_base}")
        if en_base >= confirmadas:
            print("   Ninguna escritura confirmada se perdió."
                  + (f" Hay {en_base - confirmadas} que dieron error y aun así quedaron guardadas."
                     if en_base > confirmadas else ""))
        else:
            print("   ATENCIÓN: faltan escrituras que MongoDB había confirmado.")
    except PyMongoError as error:
        print(f"   No se pudo contar los documentos ({type(error).__name__}).")


if __name__ == "__main__":
    main()
