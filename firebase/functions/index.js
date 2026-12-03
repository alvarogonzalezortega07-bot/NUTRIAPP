'use strict';
// Funciones del servidor de NUTRIAPP (Firebase, región de Madrid).
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { setGlobalOptions, logger } = require('firebase-functions/v2');
const admin = require('firebase-admin');
const copias = require('./copias');

admin.initializeApp();
setGlobalOptions({ region: 'europe-southwest1', maxInstances: 2 });

const db = () => admin.firestore();
const bucket = () => admin.storage().bucket();

/**
 * Copia diaria de TODAS las cuentas a las 03:15 (hora de Madrid), aunque la
 * app esté cerrada o el móvil apagado. Reintentos del planificador: 3.
 */
exports.copiaDiaria = onSchedule(
  { schedule: '15 3 * * *', timeZone: 'Europe/Madrid', retryCount: 3, timeoutSeconds: 540, memory: '512MiB' },
  async () => {
    const usuarios = await db().collection('users').get();
    let ok = 0;
    const fallos = [];
    for (const u of usuarios.docs) {
      try {
        await copias.copiarUsuario(db(), bucket(), u.id);
        await copias.aplicarRetencion(db(), bucket(), u.id);
        ok++;
      } catch (e) {
        // Sin datos personales en el registro: solo un identificador opaco.
        fallos.push(u.id.substring(0, 6));
        logger.error('copia_diaria_fallida', { cuenta: u.id.substring(0, 6), error: String(e && e.message) });
      }
    }
    await db().collection('ops').doc('copias').set(
      { ultimaEjecucion: new Date(), cuentas: usuarios.size, correctas: ok, fallidas: fallos.length },
      { merge: true },
    );
    logger.info('copia_diaria', { cuentas: usuarios.size, correctas: ok, fallidas: fallos.length });
    if (fallos.length) throw new Error(`Copias fallidas: ${fallos.length}`); // provoca el reintento
  },
);

/** Vigilancia: cuentas sin copia verificada en 26 h → incidencia y alerta. */
exports.vigilarCopias = onSchedule(
  { schedule: '30 9 * * *', timeZone: 'Europe/Madrid', retryCount: 1 },
  async () => {
    const sin = await copias.cuentasSinCopiaReciente(db());
    await db().collection('ops').doc('vigilancia').set({ revisada: new Date(), sinCopiaReciente: sin.length });
    if (sin.length) {
      logger.error('cuentas_sin_copia_reciente', { cuentas: sin.length });
      // Se intenta recuperar en el momento.
      for (const uid of sin) {
        try { await copias.copiarUsuario(db(), bucket(), uid, new Date(), 'recuperacion'); } catch (e) {
          logger.error('recuperacion_copia_fallida', { cuenta: uid.substring(0, 6) });
        }
      }
    }
  },
);

/** Copia manual (opcional) desde la app: misma copia verificada. */
exports.copiaManual = onCall({ enforceAppCheck: false }, async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Inicia sesión.');
  const r = await copias.copiarUsuario(db(), bucket(), req.auth.uid, new Date(), 'manual');
  return { id: r.id, estado: r.estado, sha256: r.sha256 };
});

/** Restauración solicitada por el propio usuario (users/{uid}/restauraciones). */
exports.restaurar = onDocumentCreated('users/{uid}/restauraciones/{id}', async (event) => {
  const uid = event.params.uid;
  const ref = event.data.ref;
  const { copia } = event.data.data();
  try {
    const r = await copias.restaurarCopia(db(), bucket(), uid, copia);
    await ref.update({ estado: 'hecha', terminada: new Date(), copiaPrevia: r.previa });
  } catch (e) {
    await ref.update({ estado: 'fallida', terminada: new Date(), error: String(e && e.message).substring(0, 200) });
  }
});

/**
 * Eliminación de la cuenta: solo con confirmación explícita desde la app
 * (texto «ELIMINAR»). Borra datos, archivos y copias, y la identidad.
 */
exports.eliminarCuenta = onCall(async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Inicia sesión.');
  if (!req.data || req.data.confirmacion !== 'ELIMINAR') {
    throw new HttpsError('failed-precondition', 'Falta la confirmación explícita.');
  }
  const uid = req.auth.uid;
  await db().recursiveDelete(db().collection('users').doc(uid));
  await bucket().deleteFiles({ prefix: `users/${uid}/` });
  await bucket().deleteFiles({ prefix: `backups/${uid}/` });
  await admin.auth().deleteUser(uid);
  return { eliminada: true };
});
