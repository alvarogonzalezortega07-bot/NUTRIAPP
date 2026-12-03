'use strict';
// Aislamiento entre cuentas (A y B ficticias) en Firestore y Storage.
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, setDoc, getDoc, updateDoc, deleteDoc, collection, getDocs, Timestamp } = require('firebase/firestore');
const { ref, uploadBytes, getBytes } = require('firebase/storage');

const PROYECTO = 'demo-nutriapp';
let env;

const dato = (version, contenido = '{"x":1}') => ({
  contenido, version, actualizado: Timestamp.now(), dispositivo: 'movil-a', borrado: false,
});

describe('Reglas de seguridad: cada cuenta solo ve lo suyo', () => {
  before(async () => {
    env = await initializeTestEnvironment({
      projectId: PROYECTO,
      firestore: { rules: fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8') },
      storage: { rules: fs.readFileSync(path.join(__dirname, '..', '..', 'storage.rules'), 'utf8') },
    });
  });
  after(async () => { await env.cleanup(); });
  beforeEach(async () => { await env.clearFirestore(); });

  it('una cuenta nueva empieza vacía y escribe en su espacio', async () => {
    const a = env.authenticatedContext('cuentaA').firestore();
    const vacio = await getDocs(collection(a, 'users/cuentaA/docs'));
    assert.strictEqual(vacio.size, 0);
    await assertSucceeds(setDoc(doc(a, 'users/cuentaA/docs/perfil'), dato(1)));
    await assertSucceeds(getDoc(doc(a, 'users/cuentaA/docs/perfil')));
  });

  it('B no puede leer, escribir ni listar los datos de A', async () => {
    const a = env.authenticatedContext('cuentaA').firestore();
    await setDoc(doc(a, 'users/cuentaA/docs/perfil'), dato(1));
    const b = env.authenticatedContext('cuentaB').firestore();
    await assertFails(getDoc(doc(b, 'users/cuentaA/docs/perfil')));
    await assertFails(getDocs(collection(b, 'users/cuentaA/docs')));
    await assertFails(setDoc(doc(b, 'users/cuentaA/docs/intruso'), dato(1)));
    await assertFails(getDoc(doc(b, 'users/cuentaA')));
    await assertFails(getDocs(collection(b, 'users/cuentaA/copias')));
  });

  it('sin sesión no se accede a nada', async () => {
    const anon = env.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(anon, 'users/cuentaA/docs/perfil')));
    await assertFails(setDoc(doc(anon, 'users/cuentaA/docs/perfil'), dato(1)));
  });

  it('no se pisa una versión más nueva (conflictos) ni se borra físicamente', async () => {
    const a = env.authenticatedContext('cuentaA').firestore();
    await setDoc(doc(a, 'users/cuentaA/docs/dieta'), dato(1));
    await assertSucceeds(updateDoc(doc(a, 'users/cuentaA/docs/dieta'), dato(2, '{"x":2}')));
    // Otro dispositivo con la versión antigua no puede sobrescribir.
    await assertFails(updateDoc(doc(a, 'users/cuentaA/docs/dieta'), dato(2, '{"x":"viejo"}')));
    await assertFails(deleteDoc(doc(a, 'users/cuentaA/docs/dieta')));
  });

  it('el usuario no puede falsificar copias ni operaciones del servidor', async () => {
    const a = env.authenticatedContext('cuentaA').firestore();
    await assertFails(setDoc(doc(a, 'users/cuentaA/copias/falsa'), { estado: 'verificada' }));
    await assertFails(getDoc(doc(a, 'ops/copias')));
    await assertSucceeds(setDoc(doc(a, 'users/cuentaA/restauraciones/r1'),
      { copia: 'x', solicitada: Timestamp.now(), estado: 'pendiente' }));
    await assertFails(setDoc(doc(a, 'users/cuentaA/restauraciones/r2'),
      { copia: 'x', solicitada: Timestamp.now(), estado: 'hecha' }));
  });

  it('Storage: archivos solo para su dueño; las copias, para nadie desde la app', async () => {
    const sa = env.authenticatedContext('cuentaA').storage();
    const sb = env.authenticatedContext('cuentaB').storage();
    const bytes = new Uint8Array([1, 2, 3]);
    await assertSucceeds(uploadBytes(ref(sa, 'users/cuentaA/archivos/informe.pdf'), bytes));
    await assertSucceeds(getBytes(ref(sa, 'users/cuentaA/archivos/informe.pdf')));
    await assertFails(getBytes(ref(sb, 'users/cuentaA/archivos/informe.pdf')));
    await assertFails(uploadBytes(ref(sb, 'users/cuentaA/archivos/intruso.pdf'), bytes));
    await assertFails(getBytes(ref(sa, 'backups/cuentaA/x.json.gz')));
    await assertFails(uploadBytes(ref(sa, 'backups/cuentaA/x.json.gz'), bytes));
  });
});
