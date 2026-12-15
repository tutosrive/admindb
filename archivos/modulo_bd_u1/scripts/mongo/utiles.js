// =====================================================================
// Unidad 3 · Funciones de ayuda para la consola de MongoDB
// consola.sh las carga al abrir mongosh. Léalas: son cortas y usan los
// mismos comandos que usted escribiría a mano (rs.status, rs.conf, rs.reconfig).
// =====================================================================

// estado(): una línea por nodo, con su papel y su atraso frente al primario.
globalThis.estado = function () {
  const s = rs.status();
  const configuracion = rs.conf().members;
  const primario = s.members.find((m) => m.stateStr === "PRIMARY");
  print("Replica set " + s.set + (primario ? "" : "   (en este momento NO hay primario)"));
  s.members.forEach((m) => {
    const c = configuracion.find((x) => x.host === m.name) || {};
    let notas = [];
    if (m.health !== 1) notas.push("SIN CONEXIÓN");
    if (primario && m.stateStr === "SECONDARY" && m.optimeDate) {
      const atraso = Math.max(0, Math.round((primario.optimeDate - m.optimeDate) / 1000));
      notas.push("atraso de " + atraso + " s");
    }
    if (c.secondaryDelaySecs > 0) notas.push("retraso configurado de " + c.secondaryDelaySecs + " s");
    if (c.priority === 0) notas.push("no puede ser primario");
    print("  " + m.name.padEnd(15) + m.stateStr.padEnd(28) + notas.join(", "));
  });
};

// retrasar("mongo3", 20): convierte ese secundario en un nodo que aplica los
// cambios 20 segundos tarde. Un nodo retrasado no puede ser primario (prioridad 0).
globalThis.retrasar = function (nodo, segundos) {
  const configuracion = rs.conf();
  const miembro = configuracion.members.find((m) => m.host.startsWith(nodo));
  if (!miembro) {
    print("No existe el nodo " + nodo + ". Use mongo1, mongo2 o mongo3.");
    return;
  }
  const primario = rs.status().members.find((m) => m.stateStr === "PRIMARY");
  if (primario && primario.name === miembro.host) {
    print(miembro.host + " es el primario en este momento. Elija uno de los secundarios.");
    return;
  }
  miembro.priority = segundos > 0 ? 0 : 1;
  miembro.secondaryDelaySecs = segundos;
  rs.reconfig(configuracion);
  print(segundos > 0
    ? miembro.host + " aplicará los cambios con " + segundos + " s de retraso."
    : miembro.host + " vuelve a ser un secundario normal.");
};

// quitarRetraso("mongo3"): deshace lo anterior.
globalThis.quitarRetraso = function (nodo) {
  retrasar(nodo, 0);
};

// resumen(cursor): lo esencial de un explain("executionStats") en un solo objeto.
// Ejemplo:  resumen(db.pedidos_xl.find({ ciudad: "Cali" }).sort({ fecha: -1 }).limit(20))
//   plan                 etapas del plan ganador, de la última a la primera
//   nReturned            documentos que devolvió la consulta
//   totalKeysExamined    entradas de índice que tuvo que recorrer
//   totalDocsExamined    documentos que tuvo que leer
//   executionTimeMillis  tiempo de ejecución en el servidor
globalThis.resumen = function (cursor) {
  const e = cursor.explain("executionStats");
  const etapas = [];
  (function recorrer(nodo) {
    if (!nodo) return;
    etapas.push(nodo.stage + (nodo.indexName ? "(" + nodo.indexName + ")" : ""));
    recorrer(nodo.inputStage);
    (nodo.inputStages || []).forEach(recorrer);
  })(e.queryPlanner.winningPlan.queryPlan || e.queryPlanner.winningPlan);
  const s = e.executionStats;
  return {
    plan: etapas.join(" <- "),
    nReturned: s.nReturned,
    totalKeysExamined: s.totalKeysExamined,
    totalDocsExamined: s.totalDocsExamined,
    executionTimeMillis: s.executionTimeMillis,
  };
};

print("Funciones disponibles: estado(), retrasar(nodo, segundos), quitarRetraso(nodo), resumen(cursor)");
