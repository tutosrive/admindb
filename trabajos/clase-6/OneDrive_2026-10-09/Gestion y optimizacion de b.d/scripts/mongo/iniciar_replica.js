// =====================================================================
// Unidad 3 · Práctica 3.4 · Inicia el replica set rs0 con tres nodos
// Ejecutar una sola vez, con los tres contenedores encendidos:
//   docker compose exec mongo1 mongosh --quiet /scripts/iniciar_replica.js
// Se puede repetir sin riesgo: si ya está iniciado, solo informa el estado.
// =====================================================================
const config = {
  _id: "rs0",
  members: [
    { _id: 0, host: "mongo1:27017" },
    { _id: 1, host: "mongo2:27017" },
    { _id: 2, host: "mongo3:27017" },
  ],
};

let iniciado = true;
try {
  rs.status();
} catch (e) {
  iniciado = false;
}

if (iniciado) {
  print("El replica set ya estaba iniciado.");
} else {
  rs.initiate(config);
  print("Replica set iniciado. Esperando la elección del primario...");
}

let primario = null;
for (let intento = 0; intento < 60 && !primario; intento++) {
  sleep(1000);
  try {
    primario = rs.status().members.find((m) => m.stateStr === "PRIMARY");
  } catch (e) {
    // todavía no responde: se vuelve a intentar
  }
}
print(primario
  ? "Primario elegido: " + primario.name
  : "Todavía no hay primario. Abra la consola y ejecute estado() dentro de unos segundos.");
