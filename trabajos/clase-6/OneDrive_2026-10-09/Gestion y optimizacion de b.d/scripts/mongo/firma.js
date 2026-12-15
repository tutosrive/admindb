// =====================================================================
// Firma de ejecución del replica set de MongoDB (prácticas 3.4 y 3.5)
//
// Cada replica set recibe un identificador único al iniciarse: una entrega
// copiada lleva el identificador de otro grupo de servidores.
// Ejecutar con su código (o los dos de la pareja, unidos con guion):
//   docker compose exec -e CODIGO=1002345678 mongo1 mongosh --quiet /scripts/firma.js
// Copie la línea FIRMA|... al final del entregable.
// =====================================================================
const codigo = process.env.CODIGO;
if (!codigo) {
  print("Falta su código. Ejecute:  docker compose exec -e CODIGO=SU_CODIGO mongo1 mongosh --quiet /scripts/firma.js");
} else {
  const rsId = rs.conf().settings.replicaSetId.toString();
  const verificacion = require("crypto").createHash("md5")
    .update(codigo + "|" + rsId + "|TiendaCafé").digest("hex").slice(0, 10);
  const fecha = new Date().toISOString().slice(0, 16).replace("T", " ");
  print("FIRMA|" + codigo + "|replicaset=" + rsId + "|fecha=" + fecha + "|verificacion=" + verificacion);
}
