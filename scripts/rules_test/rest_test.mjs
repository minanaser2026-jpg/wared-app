// اختبار القواعد على محاكي Firestore عبر REST — من غير أي مكتبة خارجية.
const HOST = 'http://127.0.0.1:8099';
const P = 'wared-rules-test';
const BASE = `${HOST}/v1/projects/${P}/databases/(default)/documents`;
const OWNER = 'owner_uid_1', CASHIER = 'cashier_uid_1', STORE = 'store_abc';

const val = (v) => {
  if (typeof v === 'string') return { stringValue: v };
  if (typeof v === 'number') return { integerValue: String(v) };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(val) } };
  return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, val(x)])) } };
};
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, val(v)]));

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
function token(uid) {
  const now = Math.floor(Date.now() / 1000);
  return `${b64({ alg: 'none', typ: 'JWT' })}.${b64({
    iss: 'wared-rules-test', aud: 'wared-rules-test', sub: uid, user_id: uid,
    iat: now, exp: now + 3600, firebase: { sign_in_provider: 'custom', identities: {} },
  })}.`;
}

async function req(uid, method, path, body) {
  const r = await fetch(`${BASE}${path}`, {
    method,
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token(uid)}` },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (r.status >= 400 && r.status !== 403) {
    const t = await r.text();
    console.log('DEBUG', method, path, r.status, t.slice(0, 300));
  }
  return r.status;
}

const results = [];
function check(name, got, want) {
  const ok = got === want;
  results.push({ name, got, want, ok });
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}  (HTTP ${got}, متوقع ${want})`);
}

async function seed() {
  // مالك المحل بيعدّي من غير قواعد
  const docs = [
    [`/stores/${STORE}`, { ownerUid: OWNER, name: 'بقالة النور' }],
    [`/stores/${STORE}/members/${CASHIER}`, { role: 'cashier', permissions: [] }],
    [`/stores/${STORE}/members/cashier_full`, { role: 'cashier', permissions: ['invoice.create'] }],
  ];
  for (const [path, data] of docs) {
    const s = await req(OWNER, 'PATCH', `${path}`, { fields: fields(data) });
    if (s !== 200) throw new Error(`seed failed ${path} -> ${s}`);
  }
}

const op = (extra) => ({ fields: fields({ deviceId: 'dev_1', tbl: 'invoices', op: 'insert', ts: 1, ...extra }) });

await seed();

// 1) الكاشير بصلاحيات مقفولة مايقدرش يرفع عملية فاتورة
check('كاشير مقفول يرفع فاتورة → مرفوض', await req(CASHIER, 'POST', `/stores/${STORE}/sync_ops`, op({})), 403);
// 2) لكن يقرأ المحل (المزامنة شغالة)
check('كاشير مقفول يقرأ المحل → مسموح', await req(CASHIER, 'GET', `/stores/${STORE}`), 200);
// 3) ويقرأ عمليات المزامنة
check('كاشير مقفول يقرأ sync_ops → مسموح', await req(CASHIER, 'GET', `/stores/${STORE}/sync_ops`), 200);
// 4) كاشير عنده invoice.create
check('كاشير عنده invoice.create يرفع فاتورة → مسموح', await req('cashier_full', 'POST', `/stores/${STORE}/sync_ops`, op({})), 200);
// 5) ونفسه مايقدرش يرفع مصروف
check('نفس الكاشير يرفع مصروف → مرفوض', await req('cashier_full', 'POST', `/stores/${STORE}/sync_ops`, op({ tbl: 'expenses' })), 403);
// 6) ولا يضيف موظف
check('نفس الكاشير يضيف موظف → مرفوض', await req('cashier_full', 'POST', `/stores/${STORE}/sync_ops`, op({ tbl: 'employees' })), 403);
// 7) عملية من غير جهاز
check('عملية بدون deviceId → مرفوض', await req('cashier_full', 'POST', `/stores/${STORE}/sync_ops`, { fields: fields({ tbl: 'invoices', op: 'insert' }) }), 403);
// 8) المالك يرفع مصروف
check('المالك يرفع مصروف → مسموح', await req(OWNER, 'POST', `/stores/${STORE}/sync_ops`, op({ tbl: 'expenses' })), 200);
// 9) سجل التعديلات: كاتب مختلف
check('audit_log باسم حد تاني → مرفوض', await req('cashier_full', 'POST', `/stores/${STORE}/audit_log`, { fields: fields({ deviceId: 'dev_1', action: 'بيع', actor_uid: 'someone_else' }) }), 403);
// 10) والكاتب نفسه
check('audit_log باسم صاحبه → مسموح', await req('cashier_full', 'POST', `/stores/${STORE}/audit_log`, { fields: fields({ deviceId: 'dev_1', action: 'بيع', actor_uid: 'cashier_full' }) }), 200);
// 11) الكاشير يسجّل جهازه
check('كاشير يسجّل جهازه → مسموح', await req(CASHIER, 'PATCH', `/stores/${STORE}/_devices/dev_1`, { fields: fields({ last: 1 }) }), 200);
// 12) غريب مايقرأش
check('مستخدم غريب يقرأ المحل → مرفوض', await req('stranger_uid', 'GET', `/stores/${STORE}`), 403);


// ---------- الانضمام بالكود ----------
const NEWDEV = 'new_device_uid';
const CODE = '763358';

// المالك بيسجّل كود محله
check('المالك يسجّل كود المحل → مسموح',
  await req(OWNER, 'PATCH', `/shop_codes/${CODE}`, { fields: fields({ storeId: STORE, ownerUid: OWNER }) }), 200);
// حد تاني مايقدرش يسجّل كود لنفسه على متجر مش بتاعه
check('مستخدم غريب يسجّل كود مش بتاعه → مرفوض',
  await req('stranger_uid', 'PATCH', `/shop_codes/999999`, { fields: fields({ storeId: STORE, ownerUid: 'stranger_uid' }) }), 403);
// الجهاز الجديد يعرف يوصل للمتجر من الكود
check('جهاز جديد يقرأ مستند الكود → مسموح',
  await req(NEWDEV, 'GET', `/shop_codes/${CODE}`), 200);
// ومش قادر يقرأ المتجر نفسه قبل الموافقة
check('جهاز جديد يقرأ المتجر قبل الموافقة → مرفوض',
  await req(NEWDEV, 'GET', `/stores/${STORE}`), 403);
// ومش قادر يقرأ الموظفين
check('جهاز جديد يقرأ الموظفين قبل الموافقة → مرفوض',
  await req(NEWDEV, 'GET', `/stores/${STORE}/employees`), 403);
// يكتب طلب انضمام بكود صح
check('جهاز جديد يبعت طلب انضمام بكود صح → مسموح',
  await req(NEWDEV, 'PATCH', `/stores/${STORE}/join_requests/${NEWDEV}`, { fields: fields({ code: CODE, at: 1 }) }), 200);
// طلب بكود غلط
check('طلب انضمام بكود غلط → مرفوض',
  await req(NEWDEV, 'PATCH', `/stores/${STORE}/join_requests/other_uid`, { fields: fields({ code: '000000', at: 1 }) }), 403);
// طلب باسم حد تاني
check('طلب انضمام باسم مستخدم تاني → مرفوض',
  await req(NEWDEV, 'PATCH', `/stores/${STORE}/join_requests/stranger_uid`, { fields: fields({ code: CODE, at: 1 }) }), 403);
// المالك بيشوف الطلب
check('المالك يقرأ الطلبات → مسموح',
  await req(OWNER, 'GET', `/stores/${STORE}/join_requests`), 200);
// صاحب الطلب بيشوف حالته
check('صاحب الطلب يقرأ طلبه → مسموح',
  await req(NEWDEV, 'GET', `/stores/${STORE}/join_requests/${NEWDEV}`), 200);
// الموافقة: المالك بيكتب عضوية
check('المالك يوافق ويكتب عضوية → مسموح',
  await req(OWNER, 'PATCH', `/stores/${STORE}/members/${NEWDEV}`, { fields: fields({ role: 'cashier', permissions: ['invoice.create'] }) }), 200);
// بعد الموافقة الجهاز يقرأ المتجر
check('الجهاز الجديد يقرأ المتجر بعد الموافقة → مسموح',
  await req(NEWDEV, 'GET', `/stores/${STORE}`), 200);
// والجهاز الجديد مايضيفش عضو لنفسه لوحده
check('جهاز جديد يكتب عضوية لنفسه → مرفوض',
  await req('another_uid', 'PATCH', `/stores/${STORE}/members/another_uid`, { fields: fields({ role: 'owner', permissions: ['settings.manage'] }) }), 403);

const bad = results.filter(r => !r.ok);
console.log(`\nالنتيجة: ${results.length - bad.length}/${results.length} نجحت`);
process.exit(bad.length ? 1 : 0);
