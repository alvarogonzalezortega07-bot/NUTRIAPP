'use strict';
// Copias diarias en el servidor, independientes de que la app se abra.
// Cada copia es una instantánea inmutable por cuenta: JSON canónico de todos
// los documentos (gzip) + archivos direccionados por su huella SHA-256, con
// verificación de integridad tras escribir y retención 30 días + 1 al mes
// durante 12 meses. No incluye secretos ni tokens (no existen en users/).

const crypto = require('crypto');
const zlib = require('zlib');

const RETENCION_DIAS = 30;
const RETENCION_MESES = 12;

function sha256(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

// JSON con claves ordenadas: la misma información da la misma huella.
function canonico(v) {
  if (v === null || typeof v !== 'object') return JSON.stringify(v);
  if (Array.isArray(v)) return '[' + v.map(canonico).join(',') + ']';
  if (typeof v.toDate === 'function') return JSON.stringify(v.toDate().toISOString());
  return '{' + Object.keys(v).sort().map((k) => JSON.stringify(k) + ':' + canonico(v[k])).join(',') + '}';
}

function idCopia(fecha) {
  return fecha.toISOString().replace(/[:.]/g, '-');
}

/** Crea y verifica la copia de una cuenta. Devuelve el registro guardado. */
async function copiarUsuario(db, bucket, uid, ahora = new Date(), motivo = 'diaria') {
  const docs = await db.collection('users').doc(uid).collection('docs').get();
  const datos = {};
  docs.forEach((d) => { datos[d.id] = d.data(); });

  // Archivos de la cuenta: se copian una sola vez por contenido.
  const [archivos] = await bucket.getFiles({ prefix: `users/${uid}/` });
  const manifiesto = [];
  for (const f of archivos) {
    if (f.name.endsWith('/')) continue;
    const [contenido] = await f.download();
    const huella = sha256(contenido);
    const destino = bucket.file(`backups/${uid}/archivos/${huella}`);
    const [existe] = await destino.exists();
    if (!existe) {
      await destino.save(contenido, { resumable: false, metadata: { metadata: { sha256: huella } } });
    }
    manifiesto.push({ ruta: f.name.substring(`users/${uid}/`.length), sha256: huella, bytes: contenido.length });
  }
  manifiesto.sort((a, b) => a.ruta.localeCompare(b.ruta));

  const id = idCopia(ahora);
  const cuerpo = Buffer.from(canonico({ uid, creada: ahora.toISOString(), motivo, datos, archivos: manifiesto }));
  const huella = sha256(cuerpo);
  const comprimido = zlib.gzipSync(cuerpo);
  const objeto = bucket.file(`backups/${uid}/${id}.json.gz`);
  // Nunca se sobrescribe una copia existente (comprobación explícita y,
  // en Cloud Storage, además la condición ifGenerationMatch: 0).
  const [yaExiste] = await objeto.exists();
  if (yaExiste) throw new Error(`La copia ${id} ya existe y es inmutable`);
  await objeto.save(comprimido, {
    resumable: false,
    preconditionOpts: { ifGenerationMatch: 0 },
    metadata: { contentType: 'application/gzip', metadata: { sha256: huella, motivo } },
  });

  // Verificación: se vuelve a leer y se comprueba la huella.
  const [leido] = await objeto.download();
  const verificada = sha256(zlib.gunzipSync(leido)) === huella;
  const registro = {
    creada: ahora,
    sha256: huella,
    bytes: comprimido.length,
    documentos: Object.keys(datos).length,
    archivos: manifiesto.length,
    motivo,
    estado: verificada ? 'verificada' : 'fallida',
  };
  await db.collection('users').doc(uid).collection('copias').doc(id).set(registro);
  if (!verificada) throw new Error(`Copia ${id} de una cuenta no superó la verificación`);
  return { id, ...registro };
}

/** Ids de copias que deben conservarse: 30 días + la primera de cada mes (12). */
function aConservar(ids, ahora = new Date()) {
  const limite = ahora.getTime() - RETENCION_DIAS * 86400000;
  const fechas = ids.map((id) => ({ id, t: Date.parse(id.replace(/^(\d{4}-\d{2}-\d{2}T\d{2})-(\d{2})-(\d{2})-(\d{3})Z$/, '$1:$2:$3.$4Z')) }))
    .filter((x) => !Number.isNaN(x.t))
    .sort((a, b) => a.t - b.t);
  const conservar = new Set();
  const meses = new Set();
  for (const f of fechas) {
    if (f.t >= limite) { conservar.add(f.id); continue; }
    const d = new Date(f.t);
    const mes = `${d.getUTCFullYear()}-${d.getUTCMonth()}`;
    const edadMeses = (ahora.getUTCFullYear() - d.getUTCFullYear()) * 12 + (ahora.getUTCMonth() - d.getUTCMonth());
    if (!meses.has(mes) && edadMeses <= RETENCION_MESES) { meses.add(mes); conservar.add(f.id); }
  }
  return conservar;
}

async function aplicarRetencion(db, bucket, uid, ahora = new Date()) {
  const col = db.collection('users').doc(uid).collection('copias');
  const snap = await col.get();
  const ids = snap.docs.map((d) => d.id);
  const conservar = aConservar(ids, ahora);
  let borradas = 0;
  for (const id of ids) {
    if (conservar.has(id)) continue;
    await bucket.file(`backups/${uid}/${id}.json.gz`).delete({ ignoreNotFound: true });
    await col.doc(id).delete();
    borradas++;
  }
  return borradas;
}

/** Lee y verifica una copia (para restaurar). */
async function leerCopia(bucket, uid, id) {
  const [buf] = await bucket.file(`backups/${uid}/${id}.json.gz`).download();
  const cuerpo = zlib.gunzipSync(buf);
  const copia = JSON.parse(cuerpo.toString('utf8'));
  if (copia.uid !== uid) throw new Error('La copia no pertenece a esta cuenta');
  return { copia, sha256: sha256(cuerpo) };
}

/**
 * Restaura una copia sobre la cuenta: antes guarda una copia del estado
 * actual («antes_restaurar»); la copia de origen no se modifica.
 */
async function restaurarCopia(db, bucket, uid, id, ahora = new Date()) {
  const previa = await copiarUsuario(db, bucket, uid, ahora, 'antes_restaurar');
  const { copia, sha256: huella } = await leerCopia(bucket, uid, id);
  const reg = await db.collection('users').doc(uid).collection('copias').doc(id).get();
  if (reg.exists && reg.data().sha256 !== huella) throw new Error('La copia está dañada (huella distinta)');
  const col = db.collection('users').doc(uid).collection('docs');
  const actuales = await col.get();
  const batch = db.batch();
  const restaurados = new Set(Object.keys(copia.datos));
  actuales.forEach((d) => {
    if (!restaurados.has(d.id)) {
      batch.set(d.ref, { borrado: true, version: (d.data().version || 0) + 1, actualizado: ahora, dispositivo: 'restauracion' }, { merge: true });
    }
  });
  for (const [docId, d] of Object.entries(copia.datos)) {
    const actual = actuales.docs.find((x) => x.id === docId);
    const version = Math.max(actual ? actual.data().version || 0 : 0, d.version || 0) + 1;
    const limpio = { ...d, version, actualizado: ahora, dispositivo: 'restauracion', borrado: false };
    batch.set(col.doc(docId), limpio);
  }
  await batch.commit();
  // Archivos: se recuperan desde el almacén direccionado por contenido.
  for (const a of copia.archivos) {
    const [buf] = await bucket.file(`backups/${uid}/archivos/${a.sha256}`).download();
    if (sha256(buf) !== a.sha256) throw new Error(`Archivo dañado en la copia: ${a.ruta}`);
    await bucket.file(`users/${uid}/${a.ruta}`).save(buf, { resumable: false });
  }
  return { previa: previa.id, documentos: restaurados.size, archivos: copia.archivos.length };
}

/** Cuentas sin una copia verificada en las últimas `horas`. */
async function cuentasSinCopiaReciente(db, ahora = new Date(), horas = 26) {
  const limite = ahora.getTime() - horas * 3600000;
  const usuarios = await db.collection('users').get();
  const sin = [];
  for (const u of usuarios.docs) {
    const ult = await u.ref.collection('copias').orderBy('creada', 'desc').limit(10).get();
    const ok = ult.docs.find((d) => d.data().estado === 'verificada');
    const t = ok ? ok.data().creada.toDate().getTime() : 0;
    if (t < limite) sin.push(u.id);
  }
  return sin;
}

module.exports = {
  sha256, canonico, idCopia, copiarUsuario, aConservar, aplicarRetencion, leerCopia, restaurarCopia,
  cuentasSinCopiaReciente, RETENCION_DIAS, RETENCION_MESES,
};
