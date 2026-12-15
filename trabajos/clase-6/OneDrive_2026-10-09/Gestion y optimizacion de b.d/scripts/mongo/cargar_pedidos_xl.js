// =====================================================================
// Unidad 3 · Práctica 3.5 · Colección tienda.pedidos_xl: 300.000 pedidos
// Los valores se calculan a partir del número de pedido, así que la
// colección es idéntica en todos los equipos. Tarda cerca de un minuto.
// Se ejecuta con cargar_pedidos_xl.sh. Se puede repetir: borra la colección.
// =====================================================================
const TOTAL = 300000;
const LOTE = 5000;

// Número entre 0 y 1 que depende solo de (i, sal)
function azar(i, sal) {
  let t = (Math.imul(i, 0x9E3779B1) + Math.imul(sal, 0x85EBCA6B)) >>> 0;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}

function elegir(u, opciones) {            // opciones: [[valor, probabilidad acumulada], ...]
  for (const [valor, acumulada] of opciones) if (u < acumulada) return valor;
  return opciones[opciones.length - 1][0];
}

const CIUDADES = [["Bogotá", 0.30], ["Medellín", 0.52], ["Cali", 0.66], ["Barranquilla", 0.76],
                  ["Manizales", 0.84], ["Pereira", 0.92], ["Bucaramanga", 0.96], ["Cartagena", 1]];
const ESTADOS = [["cancelado", 0.06], ["devuelto", 0.10], ["en_transito", 0.14], ["entregado", 1]];
const PAGOS = [["tarjeta_credito", 0.35], ["tarjeta_debito", 0.55], ["pse", 0.75], ["nequi", 0.93], ["contraentrega", 1]];
const INICIO = Date.UTC(2023, 0, 1);
const SEGUNDOS = 1096 * 86400;            // del 2023-01-01 al 2025-12-31

function pedido(i) {
  return {
    _id: i,
    id_cliente: 1 + Math.floor(200000 * Math.pow(azar(i, 1), 1.5)),
    ciudad: elegir(azar(i, 2), CIUDADES),
    estado: elegir(azar(i, 3), ESTADOS),
    metodo_pago: elegir(azar(i, 4), PAGOS),
    fecha: new Date(INICIO + Math.floor(azar(i, 5) * SEGUNDOS) * 1000),
    total: 20000 + 100 * Math.floor(14800 * Math.pow(azar(i, 6), 3)),
    num_productos: 1 + Math.floor(3 * azar(i, 7)),
  };
}

const coleccion = db.getSiblingDB("tienda").pedidos_xl;
coleccion.drop();
for (let desde = 1; desde <= TOTAL; desde += LOTE) {
  const lote = [];
  for (let i = desde; i < desde + LOTE && i <= TOTAL; i++) lote.push(pedido(i));
  coleccion.insertMany(lote, { ordered: false });
  if ((desde + LOTE - 1) % 50000 === 0) print("  " + (desde + LOTE - 1) + " pedidos cargados");
}
print("Colección tienda.pedidos_xl lista: " + coleccion.countDocuments() + " documentos.");
print("Índices: " + coleccion.getIndexes().map((x) => x.name).join(", ") + "  (solo el de _id)");
