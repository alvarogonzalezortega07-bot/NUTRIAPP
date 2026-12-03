'use strict';
// Copias diarias del servidor contra los emuladores (cuentas ficticias).
const assert = require('assert');
const zlib = require('zlib');
const admin = require('firebase-admin');
const copias = require('../copias');

const PROYECTO = 'demo-nutriapp';
const BUCKET = `${PROYECTO}.appspot.com`;
let db; let bucket;

async function limpiar() {
  await db.recursiveDelete(db.collection('users'));
  const [fs] = await bucket.getFiles();
  for (const f of fs) await f.delete({ ignoreNotFound: true });
}

async function sembrar(uid, n) {
  const col = db.collection('users').doc(uid);
  await col.set({ creado: new Date() });
  for (let i = 0; i < n; i++) {
    await col.collection('docs').doc(`doc${i}`).set({
      contenido: JSON.stringify({ cuenta: uid, i }), version: 1, actualizado: new Date(), dispositivo: 'm', borrado: false,
    });
  }
  await bucket.file(`users/${uid}/archivos/informe.pdf`).save(Buffer.from(`PDF de ${uid}`), { resumable: false });
}

describe('Copias diarias en el servidor', () => {
  before(() => {
    admin.initializeApp({ projectId: PROYECTO, storageBucket: BUCKET });
    db = admin.firestore();
    bucket = admin.storage().bucket();
  });
  beforeEach(limpiar);

  it('crea una copia verificada, inmutable y solo con los datos de su cuenta', async () => {
    await sembrar('cuentaA', 3);
    await sembrar('cuentaB', 2);
    const r = await copias.copiarUsuario(db, bucket, 'cuentaA', new Date('2026-12-03T02:15:00Z'));
    assert.strictEqual(r.estado, 'verificada');
    assert.strictEqual(r.documentos, 3);
    assert.strictEqual(r.archivos, 1);
    const { copia, sha256 } = await copias.leerCopia(bucket, 'cuentaA', r.id);
    assert.strictEqual(sha256, r.sha256);
    assert.ok(!JSON.stringify(copia).includes('cuentaB'), 'no debe contener datos de otra cuenta');
    const reg = await db.doc(`users/cuentaA/copias/${r.id}`).get();
    assert.strictEqual(reg.data().estado, 'verificada');
    // Inmutable: no se puede volver a escribir la misma copia.
    await assert.rejects(copias.copiarUsuario(db, bucket, 'cuentaA', new Date('2026-12-03T02:15:00Z')));
  });

  it('restaura en otra situación sin modificar la copia de origen y guarda antes el estado actual', async () => {
    await sembrar('cuentaA', 2);
    const r = await copias.copiarUsuario(db, bucket, 'cuentaA', new Date('2026-12-01T02:15:00Z'));
    const [antes] = await bucket.file(`backups/cuentaA/${r.id}.json.gz`).download();
    // Cambios posteriores (y un archivo perdido).
    await db.doc('users/cuentaA/docs/doc0').update({ contenido: '{"roto":true}', version: 2 });
    await db.doc('users/cuentaA/docs/nuevo').set({ contenido: '{}', version: 1, actualizado: new Date(), dispositivo: 'm', borrado: false });
    await bucket.file('users/cuentaA/archivos/informe.pdf').delete();
    const res = await copias.restaurarCopia(db, bucket, 'cuentaA', r.id, new Date('2026-12-02T10:00:00Z'));
    assert.ok(res.previa);
    const d0 = (await db.doc('users/cuentaA/docs/doc0').get()).data();
    assert.strictEqual(JSON.parse(d0.contenido).i, 0);
    assert.ok(d0.version >= 3, 'la versión restaurada es más nueva (se sincroniza a los dispositivos)');
    assert.strictEqual((await db.doc('users/cuentaA/docs/nuevo').get()).data().borrado, true);
    const [pdf] = await bucket.file('users/cuentaA/archivos/informe.pdf').download();
    assert.strictEqual(pdf.toString(), 'PDF de cuentaA');
    const [despues] = await bucket.file(`backups/cuentaA/${r.id}.json.gz`).download();
    assert.strictEqual(copias.sha256(despues), copias.sha256(antes), 'la copia de origen no cambia');
    const previa = await db.doc(`users/cuentaA/copias/${res.previa}`).get();
    assert.strictEqual(previa.data().motivo, 'antes_restaurar');
  });

  it('detecta una copia dañada y no restaura', async () => {
    await sembrar('cuentaA', 1);
    const r = await copias.copiarUsuario(db, bucket, 'cuentaA', new Date('2026-12-01T02:15:00Z'));
    const falsa = zlib.gzipSync(Buffer.from(JSON.stringify({ uid: 'cuentaA', datos: {}, archivos: [] })));
    await bucket.file(`backups/cuentaA/${r.id}.json.gz`).save(falsa, { resumable: false });
    await assert.rejects(copias.restaurarCopia(db, bucket, 'cuentaA', r.id, new Date('2026-12-02T10:00:00Z')), /dañada/);
  });

  it('retención: 30 días completos y una copia al mes durante 12 meses', () => {
    const ahora = new Date('2026-12-03T10:00:00Z');
    const ids = [];
    for (let d = 0; d < 400; d++) ids.push(copias.idCopia(new Date(ahora.getTime() - d * 86400000)));
    const c = copias.aConservar(ids, ahora);
    // 30 días recientes + ~12 mensuales.
    assert.ok(c.size >= 41 && c.size <= 44, `conservadas: ${c.size}`);
    assert.ok(c.has(ids[0]) && c.has(ids[29]));
    assert.ok(!c.has(ids[399]), 'más de 12 meses: fuera');
  });

  it('vigilancia: detecta cuentas sin copia en las últimas 26 h', async () => {
    await sembrar('cuentaA', 1);
    await sembrar('cuentaB', 1);
    const ahora = new Date('2026-12-03T09:30:00Z');
    await copias.copiarUsuario(db, bucket, 'cuentaA', new Date('2026-12-03T02:15:00Z'));
    const sin = await copias.cuentasSinCopiaReciente(db, ahora);
    assert.deepStrictEqual(sin, ['cuentaB']);
  });
});
