// اختبار قواعد Firestore على محاكي حقيقي — مش على نص الملف.
//
// اللي حصل قبل كده: جهاز كاشير بيولّد صف تدقيق، والقاعدة بترفضه، والـbatch
// كله بيسقط والمزامنة تقف. الاختبار ده بيشغّل القواعد نفسها اللي بتشتغل على
// السيرفر، وبيتأكد إن اللي لازم يعدّي بيعدّي واللي لازم يتوقف بيتوقف.
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc } from 'firebase/firestore';

const STORE = 'storeA';
const OWNER = 'uid-owner';
const CASHIER = 'uid-cashier';
const MANAGER = 'uid-manager';
const STRANGER = 'uid-stranger';

let env;

test.before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-wared',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, `stores/${STORE}`), {
      ownerUid: OWNER, name: 'بقالة النور', country: 'eg', created_at: '2026-01-01T00:00:00.000',
    });
    await setDoc(doc(db, `stores/${STORE}/members/${OWNER}`), { role: 'owner', permissions: [] });
    await setDoc(doc(db, `stores/${STORE}/members/${CASHIER}`), {
      role: 'cashier', permissions: ['invoice.create', 'stock.edit'],
    });
    await setDoc(doc(db, `stores/${STORE}/members/${MANAGER}`), {
      role: 'manager', permissions: ['settings.manage', 'invoice.create'],
    });
  });
});

test.after(async () => {
  await env.cleanup();
});

function op(id, tbl, extra = {}) {
  return {
    op_id: id, device_id: 'dev-1', deviceId: 'dev-1', kind: 'upsert', tbl,
    row_id: 'row-1', payload: {}, hlc: 1, created_at: '2026-12-31T00:00:00.000', ...extra,
  };
}

test('كاشير: فاتورة وصف تدقيق بيتقبلوا', async () => {
  const db = env.authenticatedContext(CASHIER).firestore();
  await assertSucceeds(setDoc(doc(db, `stores/${STORE}/sync_ops/inv-1`), op('inv-1', 'invoices')));
  await assertSucceeds(setDoc(doc(db, `stores/${STORE}/sync_ops/aud-1`),
      op('aud-1', 'audit_log', { actor_uid: CASHIER })));
});

test('كاشير: صف تدقيق باسم حد تاني بيترفض', async () => {
  const db = env.authenticatedContext(CASHIER).firestore();
  await assertFails(setDoc(doc(db, `stores/${STORE}/sync_ops/aud-2`),
      op('aud-2', 'audit_log', { actor_uid: OWNER })));
});

test('كاشير: عملية على مستند المحل بترفض (المحل لصاحبه بس)', async () => {
  const db = env.authenticatedContext(CASHIER).firestore();
  await assertFails(setDoc(doc(db, `stores/${STORE}/sync_ops/store-1`), op('store-1', 'stores')));
});

test('مدير: الإعدادات بتتقبل، ومستند المحل مرفوض', async () => {
  const db = env.authenticatedContext(MANAGER).firestore();
  await assertSucceeds(setDoc(doc(db, `stores/${STORE}/sync_ops/set-1`), op('set-1', 'settings')));
  await assertFails(setDoc(doc(db, `stores/${STORE}/sync_ops/store-2`), op('store-2', 'stores')));
});

test('صاحب المحل: مستند المحل بيعدّي', async () => {
  const db = env.authenticatedContext(OWNER).firestore();
  await assertSucceeds(setDoc(doc(db, `stores/${STORE}/sync_ops/store-3`), op('store-3', 'stores')));
});

test('غريب مش عضو: مفيش أي كتابة', async () => {
  const db = env.authenticatedContext(STRANGER).firestore();
  await assertFails(setDoc(doc(db, `stores/${STORE}/sync_ops/x-1`), op('x-1', 'invoices')));
});
