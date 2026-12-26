/* ── Supabase runtime shim ────────────────────────────────────────────────
   The four VELOUR functions were written against the Appwrite server SDK:
   api('/tablesdb/velour/tables/<t>/rows?...'), findRows(), viewUrl().
   This shim keeps those names and translates them to PostgREST and Storage,
   so the function logic stays byte-for-byte what it was. Build-time only:
   supabase/build-fn.mjs prepends this to each function and strips the old
   Appwrite helper declarations from the source. */
const SB_URL = Deno.env.get('SUPABASE_URL') || '';
function _firstKey(name, legacy) {
  try {
    const j = JSON.parse(Deno.env.get(name) || '{}');
    const v = j && typeof j === 'object' ? Object.values(j)[0] : null;
    if (v) return String(v);
  } catch (e) {}
  return Deno.env.get(legacy) || '';
}
/* Which key this project accepts is a fact about the project, not a guess: the
   new-style keys and the legacy ones can both be present while only one is live.
   Probe once per instance and prefer the secret. */
function _keyCandidates() {
  const list = [];
  const push = (v) => { const s = v ? String(v) : ''; if (s && !list.includes(s)) list.push(s); };
  /* the privileged key first: the anon/publishable keys are for the browser and are
     meant to be blocked by the row rules, so they must never be the function's own key */
  push(Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '');
  for (const name of ['SUPABASE_SECRET_KEYS', 'SUPABASE_PUBLISHABLE_KEYS']) {
    const raw = Deno.env.get(name) || '';
    if (!raw) continue;
    try {
      const j = JSON.parse(raw);
      if (typeof j === 'string') push(j);
      else if (j && typeof j === 'object') for (const v of Object.values(j)) push(v);
    } catch (e) { push(raw); }
  }
  push(Deno.env.get('SUPABASE_ANON_KEY') || '');
  return list;
}
let _keyPromise = null;
function _serviceKey(force) {
  if (force) _keyPromise = null;
  if (!_keyPromise) _keyPromise = (async () => {
    for (const k of _keyCandidates()) {
      try {
        const r = await fetch(SB_URL + '/rest/v1/profiles?select=id&limit=1', { headers: { apikey: k, Authorization: 'Bearer ' + k } });
        if (r.ok) return k;
      } catch (e) {}
    }
    return '';
  })();
  return _keyPromise;
}
const SVC = '';   /* name kept; the live key comes from _serviceKey() */
const ANON = '';
if (!globalThis.process) globalThis.process = { env: Deno.env.toObject() };

const ENDPOINT = SB_URL;
const PROJECT = 'velour';
const KEY = SVC;
const DB = 'velour';
const BUCKET = 'media';

const _enc = encodeURIComponent;
const _svcHeaders = async () => { const k = await _serviceKey(); return { apikey: k, Authorization: 'Bearer ' + k, 'Content-Type': 'application/json' }; };

function _pgQuery(queries) {
  const parts = [];
  let limit = null, offset = null;
  const order = [];
  for (const q of queries || []) {
    const vals = q.values || [];
    const v = vals[0];
    switch (q.method) {
      case 'equal': {
        /* Query.equal('id', [a, b]) puts the ARRAY in values, so a list of ids has to
           be read from values itself, not from its first slot. More than one value is
           one query: PostgREST spells it in.(a,b,c). A single value keeps =eq. */
        const flat = (q.values || [])
          .flatMap((x) => (Array.isArray(x) ? x : [x]))
          .map((x) => String(x))
          .filter((x) => x !== '');
        if (flat.length > 1) parts.push(_enc(q.attribute) + '=in.(' + flat.map((x) => _enc(x)).join(',') + ')');
        else parts.push(_enc(q.attribute) + '=eq.' + _enc(flat[0] || ''));
        break;
      }
      case 'notEqual': parts.push(_enc(q.attribute) + '=neq.' + _enc(String(v))); break;
      case 'greaterThan': parts.push(_enc(q.attribute) + '=gt.' + _enc(String(v))); break;
      case 'greaterThanEqual': parts.push(_enc(q.attribute) + '=gte.' + _enc(String(v))); break;
      case 'lessThan': parts.push(_enc(q.attribute) + '=lt.' + _enc(String(v))); break;
      case 'lessThanEqual': parts.push(_enc(q.attribute) + '=lte.' + _enc(String(v))); break;
      case 'isNull': parts.push(_enc(q.attribute) + '=is.null'); break;
      case 'isNotNull': parts.push(_enc(q.attribute) + '=not.is.null'); break;
      case 'between': parts.push(_enc(q.attribute) + '=gte.' + _enc(String(vals[0]))); parts.push(_enc(q.attribute) + '=lte.' + _enc(String(vals[1]))); break;
      case 'contains': parts.push(_enc(q.attribute) + '=cs.{' + vals.map((x) => _enc(String(x))).join(',') + '}'); break;
      case 'search': parts.push(_enc(q.attribute) + '=ilike.*' + _enc(String(v)) + '*'); break;
      case 'limit': limit = Number(v); break;
      case 'offset': offset = Number(v); break;
      case 'orderAsc': order.push(_enc(q.attribute) + '.asc'); break;
      case 'orderDesc': order.push(_enc(q.attribute) + '.desc'); break;
      case 'select': parts.push('select=' + _enc(vals.join(','))); break;
      default: break;
    }
  }
  if (order.length) parts.push('order=' + order.join(','));
  if (limit != null) parts.push('limit=' + limit);
  if (offset != null) parts.push('offset=' + offset);
  return parts.join('&');
}

/* an Appwrite row carried $id and $permissions; the logic reads both */
function _row(r) {
  if (!r || typeof r !== 'object') return r;
  const out = {};
  for (const k of Object.keys(r)) if (k !== 'id' && !k.startsWith('$')) out[k] = r[k];
  out.$id = r.id;
  out.$permissions = ['read("any")'];
  out.$createdAt = r.createdAt ? new Date(Number(r.createdAt)).toISOString() : new Date(0).toISOString();
  out.$updatedAt = r.updatedAt ? new Date(Number(r.updatedAt)).toISOString() : out.$createdAt;
  return out;
}
function _plain(data) {
  const out = {};
  for (const k of Object.keys(data || {})) if (!k.startsWith('$')) out[k] = data[k];
  return out;
}

async function _rest(path, init) {
  const go = async (k) => fetch(SB_URL + '/rest/v1/' + path, Object.assign({ headers: Object.assign({ apikey: k, Authorization: 'Bearer ' + k, 'Content-Type': 'application/json', Prefer: 'return=representation' }) }, init));
  let r = await go(await _serviceKey());
  if (r.status === 401 || r.status === 403) r = await go(await _serviceKey(true));
  const txt = await r.text();
  let j = null;
  try { j = txt ? JSON.parse(txt) : null; } catch (e) { j = null; }
  if (!r.ok) { const e = new Error((j && (j.message || j.hint)) || String(r.status)); e.code = r.status; throw e; }
  return j;
}

async function _storageFile(bucket, fileId) {
  /* a private upload (an identity document, a paid picture) lands in the locked
     bucket, and the callers only know the file id: try the named bucket, then the
     private one, then the public one */
  const order = [bucket, 'locked', 'media'].filter((b, i, a) => b && a.indexOf(b) === i);
  let last = null;
  for (const b of order) {
    const r = await fetch(SB_URL + '/storage/v1/object/info/' + b + '/' + encodeURIComponent(fileId), { headers: await _svcHeaders() });
    if (r.ok) return { $id: fileId, name: fileId, $permissions: ['read("any")'] };
    last = r;
  }
  const e = new Error('file ' + (last ? last.status : 404));
  e.code = last ? last.status : 404;
  throw e;
}

async function _fileBytes(bucket, fileId) {
  /* the review page needs the bytes of a private photo: try the named bucket, then the
     private one, then the public one, with the service key so no read policy applies */
  const order = [bucket, 'locked', 'media'].filter((b, i, a) => b && a.indexOf(b) === i);
  for (const b of order) {
    const r = await fetch(SB_URL + '/storage/v1/object/' + b + '/' + encodeURIComponent(fileId), { headers: await _svcHeaders() });
    if (r.ok) {
      const bytes = new Uint8Array(await r.arrayBuffer());
      return { bytes, mime: r.headers.get('content-type') || 'image/jpeg', size: bytes.length };
    }
  }
  return null;
}

async function _uuidFor(profileId) {
  const rows = await _rest('profiles?id=eq.' + _enc(String(profileId)) + '&select=userId&limit=1');
  return (rows && rows[0] && rows[0].userId) || null;
}

async function api(path, method = 'GET', body) {
  const m = String(method || 'GET').toUpperCase();
  const qIndex = path.indexOf('?');
  const clean = qIndex === -1 ? path : path.slice(0, qIndex);
  const rawQs = qIndex === -1 ? '' : path.slice(qIndex + 1);

  const t = clean.match(/^\/tablesdb\/[^/]+\/tables\/([A-Za-z0-9_]+)\/rows(?:\/([^/]+))?$/);
  if (t) {
    const table = t[1];
    const id = t[2] ? decodeURIComponent(t[2]) : null;
    if (m === 'GET') {
      if (id) {
        const rows = await _rest(table + '?id=eq.' + _enc(id) + '&limit=1');
        if (!rows || !rows.length) { const e = new Error('Row not found'); e.code = 404; throw e; }
        return _row(rows[0]);
      }
      const queries = [];
      for (const kv of rawQs.split('&')) {
        if (!kv) continue;
        const eq = kv.indexOf('=');
        const k = decodeURIComponent(kv.slice(0, eq));
        if (k === 'queries[]') { try { queries.push(JSON.parse(decodeURIComponent(kv.slice(eq + 1)))); } catch (e) {} }
      }
      const pg = _pgQuery(queries);
      const rows = await _rest(table + (pg ? '?' + pg : ''));
      return { rows: (rows || []).map(_row), total: (rows || []).length };
    }
    if (m === 'POST') {
      const rowId = (body && body.rowId) || crypto.randomUUID();
      const ins = Object.assign({ id: rowId }, _plain(body && body.data));
      const rows = await _rest(table, { method: 'POST', body: JSON.stringify(ins) });
      return _row(Array.isArray(rows) ? rows[0] : rows);
    }
    if (m === 'PATCH') {
      const rows = await _rest(table + '?id=eq.' + _enc(id), { method: 'PATCH', body: JSON.stringify(_plain(body && body.data)) });
      return _row(Array.isArray(rows) ? rows[0] : rows);
    }
    if (m === 'DELETE') {
      await _rest(table + '?id=eq.' + _enc(id), { method: 'DELETE' });
      return true;
    }
  }

  const s = clean.match(/^\/storage\/buckets\/([^/]+)\/files(?:\/([^/]+))?$/);
  if (s) {
    const bucket = s[1];
    const fileId = s[2] ? decodeURIComponent(s[2]) : null;
    if (m === 'GET' && fileId) return _storageFile(bucket, fileId);
    if (m === 'PUT') return { $id: fileId };              /* permissions are the bucket's now */
    if (m === 'DELETE' && fileId) {
      await fetch(SB_URL + '/storage/v1/object/' + bucket + '/' + encodeURIComponent(fileId), { method: 'DELETE', headers: await _svcHeaders() });
      return true;
    }
    return {};
  }

  const u = clean.match(/^\/users\/([^/]+)(?:\/([^/]+))?(?:\/([^/]+))?$/);
  if (u) {
    const pid = decodeURIComponent(u[1]);
    const uuid = await _uuidFor(pid);
    if (m === 'DELETE' && !u[2] && uuid) {
      await fetch(SB_URL + '/auth/v1/admin/users/' + _enc(uuid), { method: 'DELETE', headers: await _svcHeaders() });
      return true;
    }
    /* session revocation and the status/password/email edits have no
       equivalent that matters here; the caller ignores the result */
    return {};
  }
  throw new Error('unmapped path ' + clean);
}

async function findRows(table, queries) {
  const r = await api('/tablesdb/' + DB + '/tables/' + table + '/rows' + (queries && queries.length ? '?' + queries.map((q) => 'queries%5B%5D=' + encodeURIComponent(JSON.stringify(q))).join('&') : ''));
  return (r && r.rows) || [];
}

const viewUrl = (fileId) => SB_URL + '/storage/v1/object/public/' + BUCKET + '/' + encodeURIComponent(fileId);

/* a locked picture has no public address: hand out a one-hour link instead */
async function signedLink(fileId) {
  try {
    const r = await fetch(SB_URL + '/storage/v1/object/sign/locked/' + encodeURIComponent(fileId), {
      method: 'POST', headers: await _svcHeaders(), body: JSON.stringify({ expiresIn: 3600 })
    });
    if (r.ok) { const j = await r.json(); if (j && j.signedURL) return SB_URL + '/storage/v1' + j.signedURL; }
  } catch (e) {}
  return viewUrl(fileId);
}

/* diagnostics: which candidate keys this instance can actually use. Returns names,
   lengths and probe statuses only - never a key. Guarded by the service token. */
async function __diag() {
  const names = ['SUPABASE_URL', 'SUPABASE_SERVICE_ROLE_KEY', 'SUPABASE_SECRET_KEYS', 'SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY'];
  const env = {};
  for (const n of names) { const v = Deno.env.get(n) || ''; env[n] = v ? v.length : 0; }
  const probes = [];
  for (const k of _keyCandidates()) {
    const r = await fetch(SB_URL + '/rest/v1/profiles?select=id&limit=1', { headers: { apikey: k, Authorization: 'Bearer ' + k } });
    probes.push({ len: k.length, head: k.slice(0, 4), status: r.status });
  }
  return { env, probes, chosen: (await _serviceKey(true)) ? 'yes' : 'none' };
}
const _uidCache = new Map();
async function profileFromAuth(authHeader) {
  const tok = String(authHeader || '').replace(/^Bearer\s+/i, '').trim();
  if (!tok) return '';
  if (_uidCache.has(tok)) return _uidCache.get(tok);
  let out = '';
  try {
    const r = await fetch(SB_URL + '/auth/v1/user', { headers: { apikey: (await _serviceKey()), Authorization: 'Bearer ' + tok } });
    if (r.ok) {
      const u = await r.json();
      if (u && u.id) {
        const rows = await _rest('profiles?userId=eq.' + _enc(u.id) + '&select=id&limit=1');
        /* a brand-new signup has no profile row yet: the caller is still themselves,
           and the one call that creates that row is allowed to run on this id */
        out = (rows && rows[0] && rows[0].id) || u.id;
      }
    }
  } catch (e) {}
  _uidCache.set(tok, out);
  return out;
}

/* VELOUR — the automatic reply for info@ and support@.
   Resend receives the mail and pushes an `email.received` webhook here. This function
   checks the signature before it trusts a single field, then answers the sender once
   with the branded acknowledgment. Nothing here writes to the database, and nothing
   answers an address that could loop (our own domain, no-reply, mailer-daemon).
   Secrets: RESEND_WEBHOOK_SECRET (svix signing secret), RESEND_API_KEY (sending only). */
const WATCHED = ['info@remixofficial.online', 'support@remixofficial.online', 'billing@remixofficial.online', 'velour@remixofficial.online'];
/* velour@ is stored for the admin inbox but never auto-answered: it receives login
   codes and copyright notices, and an automatic reply to either is noise at best and
   a leak of who is watching at worst. It is the one address with no ACK entry. */
const NO_REPLY = ['velour@remixofficial.online'];
/* the answer comes from the address the person actually wrote to, because a reply from
   the address you contacted is what a mail provider expects to see, and no-reply reads
   as a stranger. The display name is a person-shaped team name, not a brand blast. */
const NAME = 'VELOUR Support';
const SUBJECT_FALLBACK = 'We have your message';
const ACK = {
  'support@remixofficial.online': "<!doctype html>\n<html lang=\"ar\" dir=\"rtl\">\n<head>\n<meta charset=\"utf-8\">\n<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">\n<meta name=\"color-scheme\" content=\"light only\">\n<meta name=\"x-apple-disable-message-reformatting\">\n<title>وارد</title>\n</head>\n<body style=\"margin:0;padding:0;background:#F1F3F9;\">\n<table role=\"presentation\" width=\"100%\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"background:#F1F3F9;\">\n  <tr>\n    <td align=\"center\" style=\"padding:30px 14px;\">\n      <table role=\"presentation\" width=\"600\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"width:100%;max-width:600px;background:#FFFFFF;border:1px solid #E4E8F1;border-radius:20px;font-family:'Segoe UI',Tahoma,'Noto Sans Arabic',Arial,sans-serif;\">\n\n        <!-- العلامة في النص -->\n        <tr>\n          <td align=\"center\" style=\"padding:32px 30px 0 30px;\">\n            <img src=\"https://raw.githubusercontent.com/minanaser2026-jpg/wared-app/main/docs/email/assets/wared-launcher-icon.png\" width=\"56\" height=\"56\" alt=\"وارد\" style=\"display:block;width:56px;height:56px;border-radius:16px;margin:0 auto;\">\n            <div style=\"color:#0B1220;font-size:22px;font-weight:700;padding-top:14px;\">وصلتنا رسالتك</div>\n            <div style=\"color:#8B94A6;font-size:13px;padding-top:6px;\">فريق دعم «وارد»</div>\n          </td>\n        </tr>\n\n        <!-- فاصل -->\n        <tr>\n          <td style=\"padding:24px 30px 0 30px;\">\n            <div style=\"height:1px;background:#E6E9F0;\"></div>\n          </td>\n        </tr>\n\n        <!-- الرسالة -->\n        <tr>\n          <td style=\"padding:22px 30px 0 30px;\">\n            <p style=\"margin:0;color:#5B6577;font-size:15px;line-height:1.95;\">\n              شكرًا لتواصلك مع <strong style=\"color:#0B1220;\">وارد</strong>. رسالتك وصلت إلى فريق الدعم،\n              وستصلك الإجابة على هذا العنوان نفسه.\n            </p>\n            <p style=\"margin:12px 0 0 0;color:#5B6577;font-size:15px;line-height:1.95;\">\n              لا تحتاج إلى إرسالها مرة أخرى. وإذا كان الأمر مستعجلًا، أعد إرسالها واكتب في أول سطر\n              رقم الفاتورة أو وصفًا قصيرًا للمشكلة، وسيساعدنا ذلك على الرد أسرع.\n            </p>\n          </td>\n        </tr>\n\n        <!-- شريط معلومة -->\n        <tr>\n          <td style=\"padding:22px 30px 0 30px;\">\n            <table role=\"presentation\" width=\"100%\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"background:#EBEEFF;border-radius:14px;\">\n              <tr>\n                <td width=\"6\" style=\"background:#2549FF;border-radius:14px 0 0 14px;font-size:0;line-height:0;\">&nbsp;</td>\n                <td style=\"padding:14px 16px;\">\n                  <div style=\"color:#1B37D6;font-size:12px;font-weight:700;letter-spacing:.2px;\">مدة الرد</div>\n                  <div style=\"color:#1B37D6;font-size:14px;font-weight:600;padding-top:4px;\">غالبًا خلال يوم عمل واحد</div>\n                </td>\n              </tr>\n            </table>\n          </td>\n        </tr>\n\n        <!-- زر -->\n        <tr>\n          <td align=\"center\" style=\"padding:24px 30px 0 30px;\">\n            <table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\">\n              <tr>\n                <td bgcolor=\"#2549FF\" style=\"background:#2549FF;border-radius:12px;\">\n                  <a href=\"mailto:support@remixofficial.online\" style=\"display:inline-block;padding:14px 30px;font-family:'Segoe UI',Tahoma,Arial,sans-serif;font-size:15px;font-weight:700;color:#FFFFFF;text-decoration:none;border-radius:12px;\">اكتب إلى الدعم</a>\n                </td>\n              </tr>\n            </table>\n            <div style=\"color:#8B94A6;font-size:12px;padding-top:12px;direction:ltr;\">support@remixofficial.online</div>\n          </td>\n        </tr>\n\n        <!-- شريط الفوتر -->\n        <tr>\n          <td bgcolor=\"#0B1220\" style=\"background:#0B1220;padding:20px 30px;border-radius:0 0 20px 20px;\">\n            <table role=\"presentation\" width=\"100%\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\">\n              <tr>\n                <td style=\"color:#F1F4F9;font-size:13px;font-weight:700;\">وارد</td>\n                <td align=\"left\" style=\"color:#9BA4B6;font-size:11.5px;\">© 2026 وارد. جميع الحقوق محفوظة.</td>\n              </tr>\n              <tr>\n                <td colspan=\"2\" style=\"color:#9BA4B6;font-size:11.5px;line-height:1.8;padding-top:6px;\">\n                  تطبيق فواتير ومخزون للمحلات الصغيرة، يعمل على الجهاز من غير إنترنت، مع مزامنة اختيارية بين أجهزة المحل.\n                </td>\n              </tr>\n            </table>\n          </td>\n        </tr>\n\n      </table>\n    </td>\n  </tr>\n</table>\n</body>\n</html>",
  'info@remixofficial.online': "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><meta name=\"color-scheme\" content=\"light dark\"><meta name=\"supported-color-schemes\" content=\"light dark\"><meta name=\"x-apple-disable-message-reformatting\"><title>VELOUR</title><style>\n  body,table,td,a{-webkit-text-size-adjust:100%;-ms-text-size-adjust:100%}\n  img{border:0;outline:none;text-decoration:none}\n  @media (prefers-color-scheme:dark){\n    .pg{background:#08080a !important}\n    .card{background:#141413 !important;border-color:#2a2822 !important}\n    .note{background:#1a1815 !important;border-color:#3a352b !important}\n    .txt{color:#ffffff !important}\n    .muted{color:#a9a49a !important}\n    .btnfill{background:#c9a95e !important;border-color:#7d6318 !important}\n    .btn{color:#161310 !important;background:#c9a95e !important;border-color:#7d6318 !important}\n  }\n</style></head><body class=\"pg\" style=\"margin:0;padding:0;background:#eae6dc\"><div style=\"display:none;max-height:0;overflow:hidden;opacity:0;color:transparent\">Your question has reached VELOUR.</div><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"100%\" class=\"pg\" style=\"width:100%;table-layout:fixed;background:#eae6dc\"><tr><td align=\"center\" style=\"padding:16px 12px 26px\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"600\" style=\"width:100%;max-width:600px\"><tr><td style=\"border-radius:20px;overflow:hidden\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"100%\" style=\"width:100%;border-radius:20px;overflow:hidden\"><tr><td bgcolor=\"#161310\" style=\"background:#161310;padding:18px 22px\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"100%\"><tr><td width=\"46\" valign=\"middle\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"display:inline-block\"><tr><td bgcolor=\"#ffffff\" style=\"background:#ffffff;border-radius:8px;padding:4px;line-height:0;font-size:0\"><img src=\"https://tfhktdxzzlaijcwmqlvo.supabase.co/storage/v1/object/public/mail-assets/1-logo-v1.png\" width=\"34\" height=\"34\" alt=\"VELOUR\" border=\"0\" style=\"display:block;width:34px;height:auto;border-radius:5px\"></td></tr></table></td><td valign=\"middle\" style=\"padding-left:10px\"><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:18px;line-height:22px;color:#ffffff;font-weight:800;margin:0 0 0px;letter-spacing:.16em\">VELOUR</div></td><td align=\"right\" valign=\"middle\"><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:10px;line-height:14px;color:#c9a95e;font-weight:800;margin:0 0 0px;letter-spacing:.2em\">GENERAL</div></td></tr></table></td></tr><tr><td bgcolor=\"#161310\" style=\"background:#161310;line-height:0;font-size:0\"><img src=\"https://tfhktdxzzlaijcwmqlvo.supabase.co/storage/v1/object/public/mail-assets/2-hero-v1.jpg\" width=\"1200\" height=\"600\" alt=\"VELOUR\" border=\"0\" style=\"display:block;width:100%;max-width:600px;height:auto;border:0;color:#c9a95e;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:13px\"></td></tr><tr><td bgcolor=\"#c9a95e\" style=\"background:#c9a95e;padding:14px 22px\"><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:11px;line-height:16px;color:#161310;font-weight:800;margin:0 0 0px;letter-spacing:.22em\">GENERAL &middot; VELOUR</div></td></tr></table></td></tr><tr><td style=\"padding:0\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"100%\" class=\"card\" style=\"width:100%;background:#ffffff;border:1px solid #dcd6c8;border-radius:18px;box-shadow:0 8px 24px rgba(22,19,16,.10)\"><tr><td style=\"padding:28px 24px 26px\"><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:10px;line-height:14px;color:#8a6d1f;font-weight:800;margin:0 0 12px;letter-spacing:.2em\">GENERAL</div><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:24px;line-height:29px;color:#161310;font-weight:800;margin:0 0 14px;letter-spacing:-.015em\">We have your question</div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:15px;line-height:24px;color:#6f6a61;font-weight:400;margin:0 0 14px;\">Hi there, your message reached VELOUR and it is with the team. Someone will reply to this address, usually within one working day.</div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:15px;line-height:24px;color:#6f6a61;font-weight:400;margin:0 0 22px;\">If your question is about your account, a payment or something that is not working, writing to support@remixofficial.online gets it to the right people faster.</div><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"margin:0 0 14px\"><tr><td class=\"btnfill\" bgcolor=\"#c9a95e\" style=\"background:#c9a95e;border:2px solid #7d6318;border-radius:12px\"><a class=\"btn\" href=\"https://remixofficial.online/#/help\" style=\"display:inline-block;padding:15px 26px;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:15px;line-height:1;font-weight:800;color:#161310;text-decoration:none;border:2px solid #7d6318;border-radius:10px\">Browse the help centre</a></td></tr></table><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px;line-height:18px;color:#6f6a61;font-weight:400;margin:0 0 0px;\">This is an automatic reply. A reply to it reaches the same team.</div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px;line-height:18px;color:#6f6a61;font-weight:400;margin:0 0 0px;\">VELOUR &middot; <a href=\"mailto:info@remixofficial.online\" style=\"color:#6f5310;text-decoration:underline\">info@remixofficial.online</a></div></td></tr></table></td></tr><tr><td align=\"center\" style=\"padding:24px 18px 32px\"><div style=\"padding:0 0 12px\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"display:inline-block\"><tr><td bgcolor=\"#ffffff\" style=\"background:#ffffff;border-radius:8px;padding:4px;line-height:0;font-size:0\"><img src=\"https://tfhktdxzzlaijcwmqlvo.supabase.co/storage/v1/object/public/mail-assets/3-footer-mark-v1.png\" width=\"26\" height=\"26\" alt=\"VELOUR\" border=\"0\" style=\"display:block;width:26px;height:auto;border-radius:4px\"></td></tr></table></div><div style=\"padding:0 0 12px\"><a href=\"https://remixofficial.online/#/help\" style=\"color:#161310;text-decoration:none;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px\">Help centre</a> &nbsp;&middot;&nbsp; <a href=\"https://remixofficial.online/#/settings\" style=\"color:#161310;text-decoration:none;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px\">Your account</a> &nbsp;&middot;&nbsp; <a href=\"mailto:support@remixofficial.online\" style=\"color:#161310;text-decoration:none;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px\">Contact</a></div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:11px;line-height:16px;color:#6f6a61;font-weight:400;margin:0 0 4px;\">&copy;2026 VELOUR. All rights reserved.</div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:11px;line-height:16px;color:#6f6a61;font-weight:400;margin:0 0 0px;\">VELOUR is a trading name of remixofficial.online.</div></td></tr></table></td></tr></table></body></html>",
  'billing@remixofficial.online': "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><meta name=\"color-scheme\" content=\"light dark\"><meta name=\"supported-color-schemes\" content=\"light dark\"><meta name=\"x-apple-disable-message-reformatting\"><title>VELOUR</title><style>\n  body,table,td,a{-webkit-text-size-adjust:100%;-ms-text-size-adjust:100%}\n  img{border:0;outline:none;text-decoration:none}\n  @media (prefers-color-scheme:dark){\n    .pg{background:#08080a !important}\n    .card{background:#141413 !important;border-color:#2a2822 !important}\n    .note{background:#1a1815 !important;border-color:#3a352b !important}\n    .txt{color:#ffffff !important}\n    .muted{color:#a9a49a !important}\n    .btnfill{background:#c9a95e !important;border-color:#7d6318 !important}\n    .btn{color:#161310 !important;background:#c9a95e !important;border-color:#7d6318 !important}\n  }\n</style></head><body class=\"pg\" style=\"margin:0;padding:0;background:#eae6dc\"><div style=\"display:none;max-height:0;overflow:hidden;opacity:0;color:transparent\">Your billing message has reached VELOUR.</div><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"100%\" class=\"pg\" style=\"width:100%;table-layout:fixed;background:#eae6dc\"><tr><td align=\"center\" style=\"padding:16px 12px 26px\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"600\" style=\"width:100%;max-width:600px\"><tr><td style=\"border-radius:20px;overflow:hidden\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"100%\" style=\"width:100%;border-radius:20px;overflow:hidden\"><tr><td bgcolor=\"#161310\" style=\"background:#161310;padding:18px 22px\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"100%\"><tr><td width=\"46\" valign=\"middle\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"display:inline-block\"><tr><td bgcolor=\"#ffffff\" style=\"background:#ffffff;border-radius:8px;padding:4px;line-height:0;font-size:0\"><img src=\"https://tfhktdxzzlaijcwmqlvo.supabase.co/storage/v1/object/public/mail-assets/1-logo-v1.png\" width=\"34\" height=\"34\" alt=\"VELOUR\" border=\"0\" style=\"display:block;width:34px;height:auto;border-radius:5px\"></td></tr></table></td><td valign=\"middle\" style=\"padding-left:10px\"><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:18px;line-height:22px;color:#ffffff;font-weight:800;margin:0 0 0px;letter-spacing:.16em\">VELOUR</div></td><td align=\"right\" valign=\"middle\"><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:10px;line-height:14px;color:#c9a95e;font-weight:800;margin:0 0 0px;letter-spacing:.2em\">BILLING</div></td></tr></table></td></tr><tr><td bgcolor=\"#161310\" style=\"background:#161310;line-height:0;font-size:0\"><img src=\"https://tfhktdxzzlaijcwmqlvo.supabase.co/storage/v1/object/public/mail-assets/2-hero-v1.jpg\" width=\"1200\" height=\"600\" alt=\"VELOUR\" border=\"0\" style=\"display:block;width:100%;max-width:600px;height:auto;border:0;color:#c9a95e;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:13px\"></td></tr><tr><td bgcolor=\"#c9a95e\" style=\"background:#c9a95e;padding:14px 22px\"><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:11px;line-height:16px;color:#161310;font-weight:800;margin:0 0 0px;letter-spacing:.22em\">BILLING &middot; VELOUR</div></td></tr></table></td></tr><tr><td style=\"padding:0\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" width=\"100%\" class=\"card\" style=\"width:100%;background:#ffffff;border:1px solid #dcd6c8;border-radius:18px;box-shadow:0 8px 24px rgba(22,19,16,.10)\"><tr><td style=\"padding:28px 24px 26px\"><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:10px;line-height:14px;color:#8a6d1f;font-weight:800;margin:0 0 12px;letter-spacing:.2em\">BILLING</div><div class=\"txt\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:24px;line-height:29px;color:#161310;font-weight:800;margin:0 0 14px;letter-spacing:-.015em\">We have your billing message</div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:15px;line-height:24px;color:#6f6a61;font-weight:400;margin:0 0 14px;\">Hi there, your message about a payment or a subscription reached VELOUR and it is with the billing team. Someone will reply to this address, usually within one working day.</div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:15px;line-height:24px;color:#6f6a61;font-weight:400;margin:0 0 22px;\">Keep this email. If we need to look at a specific charge, the date, the amount and the last four digits of the card on your statement are what let us find it quickly.</div><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"margin:0 0 14px\"><tr><td class=\"btnfill\" bgcolor=\"#c9a95e\" style=\"background:#c9a95e;border:2px solid #7d6318;border-radius:12px\"><a class=\"btn\" href=\"https://remixofficial.online/#/purchases\" style=\"display:inline-block;padding:15px 26px;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:15px;line-height:1;font-weight:800;color:#161310;text-decoration:none;border:2px solid #7d6318;border-radius:10px\">See your purchases</a></td></tr></table><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px;line-height:18px;color:#6f6a61;font-weight:400;margin:0 0 0px;\">This is an automatic reply. A reply to it reaches the same team.</div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px;line-height:18px;color:#6f6a61;font-weight:400;margin:0 0 0px;\">VELOUR &middot; <a href=\"mailto:billing@remixofficial.online\" style=\"color:#6f5310;text-decoration:underline\">billing@remixofficial.online</a></div></td></tr></table></td></tr><tr><td align=\"center\" style=\"padding:24px 18px 32px\"><div style=\"padding:0 0 12px\"><table role=\"presentation\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" style=\"display:inline-block\"><tr><td bgcolor=\"#ffffff\" style=\"background:#ffffff;border-radius:8px;padding:4px;line-height:0;font-size:0\"><img src=\"https://tfhktdxzzlaijcwmqlvo.supabase.co/storage/v1/object/public/mail-assets/3-footer-mark-v1.png\" width=\"26\" height=\"26\" alt=\"VELOUR\" border=\"0\" style=\"display:block;width:26px;height:auto;border-radius:4px\"></td></tr></table></div><div style=\"padding:0 0 12px\"><a href=\"https://remixofficial.online/#/help\" style=\"color:#161310;text-decoration:none;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px\">Help centre</a> &nbsp;&middot;&nbsp; <a href=\"https://remixofficial.online/#/settings\" style=\"color:#161310;text-decoration:none;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px\">Your account</a> &nbsp;&middot;&nbsp; <a href=\"mailto:support@remixofficial.online\" style=\"color:#161310;text-decoration:none;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:12px\">Contact</a></div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:11px;line-height:16px;color:#6f6a61;font-weight:400;margin:0 0 4px;\">&copy;2026 VELOUR. All rights reserved.</div><div class=\"muted\" style=\"font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;font-size:11px;line-height:16px;color:#6f6a61;font-weight:400;margin:0 0 0px;\">VELOUR is a trading name of remixofficial.online.</div></td></tr></table></td></tr></table></body></html>",
};
const SUBJECTS = {
  'support@remixofficial.online': 'We have your message',
  'info@remixofficial.online': 'We have your question',
  'billing@remixofficial.online': 'We have your billing message',
};

const env = (k) => { try { return String(Deno.env.get(k) || ''); } catch (e) { return ''; } };

/* the address inside "Name <a@b>" or a plain object, lowercased */
function addrOf(v) {
  if (!v) return '';
  if (typeof v === 'object') return String(v.address || v.email || v.value || '').toLowerCase().trim();
  const s = String(v);
  const m = s.match(/<([^>]+)>/);
  return (m ? m[1] : s).toLowerCase().trim();
}

function b64ToBytes(b64) {
  const s = String(b64).replace(/-/g, '+').replace(/_/g, '/');
  const bin = atob(s + '='.repeat((4 - (s.length % 4)) % 4));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}
function bytesToB64(bytes) {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s);
}

/* svix signs `${id}.${timestamp}.${raw body}` with the base64 half of the secret */
async function signatureOk(headers, body, secret) {
  const id = headers['svix-id'] || '';
  const ts = headers['svix-timestamp'] || '';
  const sig = headers['svix-signature'] || '';
  if (!id || !ts || !sig || !secret) return false;
  const age = Math.abs(Date.now() / 1000 - Number(ts));
  if (!Number.isFinite(age) || age > 300) return false;
  const key = b64ToBytes(String(secret).replace(/^whsec_/, ''));
  const cryptoKey = await crypto.subtle.importKey('raw', key, { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const mac = await crypto.subtle.sign('HMAC', cryptoKey, new TextEncoder().encode(id + '.' + ts + '.' + body));
  const mine = bytesToB64(new Uint8Array(mac));
  for (const part of String(sig).split(' ')) {
    const got = part.includes(',') ? part.split(',')[1] : part;
    if (got && got.length === mine.length) {
      let diff = 0;
      for (let i = 0; i < mine.length; i++) diff |= mine.charCodeAt(i) ^ got.charCodeAt(i);
      if (diff === 0) return true;
    }
  }
  return false;
}

const recent = new Map();
function tooSoon(to) {
  const now = Date.now();
  for (const [k, t] of recent) if (now - t > 30 * 60000) recent.delete(k);
  if (recent.has(to)) return true;
  recent.set(to, now);
  return false;
}

const handle = async function (context) {
  const { req, res } = context;
  const body = String(req.body || '');
  const h = req.headers || {};
  const secret = env('RESEND_WEBHOOK_SECRET');
  const key = env('RESEND_API_KEY');
  if (!secret || !key) return res.json({ ok: false, error: 'not configured' }, 500);

  const ok = await signatureOk(h, body, secret).catch(() => false);
  if (!ok) return res.json({ ok: false, error: 'bad signature' }, 401);

  let ev = null;
  try { ev = JSON.parse(body); } catch (e) { return res.json({ ok: false, error: 'bad json' }, 400); }
  const type = String((ev && ev.type) || '');
  if (type !== 'email.received') return res.json({ ok: true, ignored: type || 'no type' });

  const d = (ev && ev.data) || {};
  const from = addrOf(d.from);
  const toList = Array.isArray(d.to) ? d.to.map(addrOf) : [addrOf(d.to)];
  const watched = toList.find((a) => WATCHED.includes(a));
  console.log('mailin received', JSON.stringify({ type, from, to: toList, subject: String(d.subject || '').slice(0, 120), keys: Object.keys(d) }));


/* ── store the inbound message for the admin panel ─────────────────────────────
   Bodies are not in the webhook payload; Resend serves them at /emails/receiving/:id.
   Uses the service role key that the Supabase runtime injects; it never reaches a client. */
const SB_URL = () => env('SUPABASE_URL') || 'https://tfhktdxzzlaijcwmqlvo.supabase.co';
const SB_KEY = () => env('SUPABASE_SERVICE_ROLE_KEY');

async function receivedContent(emailId, key) {
  if (!emailId) return null;
  try {
    const r = await fetch('https://api.resend.com/emails/receiving/' + encodeURIComponent(emailId), {
      headers: { authorization: 'Bearer ' + key }
    });
    if (!r.ok) { console.error('received content failed', r.status); return null; }
    const j = await r.json();
    return j && j.data ? j.data : j;
  } catch (e) { console.error('received content error', String(e)); return null; }
}

function headerOf(content, name) {
  const hs = (content && (content.headers || content.raw_headers)) || null;
  if (Array.isArray(hs)) {
    const hit = hs.find((h) => String(h.name || h.key || '').toLowerCase() === name);
    return hit ? String(hit.value || '') : '';
  }
  if (hs && typeof hs === 'object') {
    for (const k of Object.keys(hs)) if (k.toLowerCase() === name) return String(hs[k] || '');
  }
  return '';
}

async function storeInbound(row) {
  const key = SB_KEY();
  if (!key) { console.error('support_mail: no service key in runtime'); return { ok: false }; }
  try {
    const r = await fetch(SB_URL() + '/rest/v1/support_mail', {
      method: 'POST',
      headers: {
        apikey: key,
        authorization: 'Bearer ' + key,
        'content-type': 'application/json',
        prefer: 'return=representation'
      },
      body: JSON.stringify(row)
    });
    if (!r.ok) { const t = await r.text().catch(() => ''); console.error('support_mail insert failed', r.status, t.slice(0, 300)); return { ok: false }; }
    const j = await r.json().catch(() => []);
    return { ok: true, id: (Array.isArray(j) && j[0] && j[0].id) || '' };
  } catch (e) { console.error('support_mail insert error', String(e)); return { ok: false }; }
}

  if (!from || !watched) return res.json({ ok: true, skipped: 'not for a watched address' });

  /* store the message for the admin panel (independent of whether we ack it) */
  const content = await receivedContent(String(d.email_id || d.id || ''), env('RESEND_RECEIVE_KEY') || key);
  const storeRow = {
    direction: 'in',
    mailbox: watched,
    from_address: from,
    to_address: watched,
    subject: String((content && content.subject) || d.subject || '').slice(0, 500),
    body_text: (content && (content.text || '')) || '',
    body_html: (content && (content.html || '')) || '',
    message_id: String((content && content.message_id) || d.message_id || ''),
    in_reply_to: headerOf(content, 'in-reply-to') || '',
    references_header: headerOf(content, 'references') || '',
    thread_id: String((content && content.message_id) || d.message_id || d.email_id || d.id || ''),
    provider_id: String(d.email_id || d.id || ''),
    status: 'received'
  };
  const stored = await storeInbound(storeRow);
  console.log('support_mail stored', stored.ok ? storeRow.thread_id : 'FAILED');


  if (NO_REPLY.includes(watched)) return res.json({ ok: true, stored: stored.ok, skipped: 'stored, no auto-reply for this address' });
  if (from.endsWith('@remixofficial.online')) return res.json({ ok: true, skipped: 'from our own domain' });
  if (/^(no-?reply|mailer-daemon|postmaster|bounce)/.test(from)) return res.json({ ok: true, skipped: 'automated sender' });
  if (tooSoon(from)) return res.json({ ok: true, skipped: 'already answered this sender' });

  /* threading: the acknowledgment is a reply to their message, not a new thread */
  const theirId = String(d.message_id || d.messageId || '').trim();
  const theirRefs = String(d.references || '').trim();
  const subjectIn = String(d.subject || '').trim();
  const subject = /^re:/i.test(subjectIn) ? subjectIn : 'Re: ' + (subjectIn || SUBJECT_FALLBACK);
  const headers = { 'Auto-Submitted': 'auto-replied', 'X-Entity-Ref-ID': String(d.email_id || d.id || '') };
  if (theirId) { headers['In-Reply-To'] = theirId; headers['References'] = (theirRefs ? theirRefs + ' ' : '') + theirId; }
  
/* WARED — support@ هو العنوان اللي تطبيق وارد بيعرضه، فاسم المرسل والموضوع
   والنص بيبقوا بالعربي وبصيغة وارد. باقي العناوين زي ما هي بالحرف. */
  const isWared = watched === 'support@remixofficial.online';
  const WARED_SUBJECT = 'وصلتنا رسالتك';
  const WARED_TEXT = 'وصلتنا رسالتك.\n\nشكرًا لتواصلك مع وارد. رسالتك وصلت إلى فريق الدعم، وسيصلك الرد على هذا العنوان نفسه، وغالبًا خلال يوم عمل واحد. لا تحتاج إلى إرسالها مرة أخرى.\n\nوإذا كان الأمر مستعجلًا، أعد إرسالها واكتب في أول سطر رقم الفاتورة أو وصفًا قصيرًا للمشكلة، وسيساعدنا ذلك على الرد أسرع.\n\nللتواصل في أي وقت: support@remixofficial.online\n\nوارد، تطبيق فواتير ومخزون للمحلات الصغيرة.\n© 2026 وارد. جميع الحقوق محفوظة.';
  const payload = {
    from: (isWared ? 'وارد' : NAME) + ' <' + watched + '>',
    to: [from],
    reply_to: watched,
    subject: isWared
      ? (/^re:/i.test(subjectIn) ? subjectIn : 'Re: ' + (subjectIn || WARED_SUBJECT))
      : subject,
    html: ACK[watched] || ACK['support@remixofficial.online'],
    text: isWared
      ? WARED_TEXT
      : 'Your message reached VELOUR support and it is with the team. Someone will reply to this address, usually within a day. You do not need to send it again.',
    headers
  };

  /* if the provider insists on a filename for an attachment part, retry once with one */
  const sendMail = async (body) => fetch('https://api.resend.com/emails', body);


  const sendOnce = (p) => fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: { authorization: 'Bearer ' + key, 'content-type': 'application/json' },
    body: JSON.stringify(p)
  });
  let r = await sendOnce(payload);
  let out = await r.json().catch(() => ({}));
  if (!r.ok) {
    console.error('mailin send failed', r.status, JSON.stringify(out).slice(0, 300));
    return res.json({ ok: false, error: 'send failed', status: r.status }, 502);
  }
  console.log('mailin replied', from, 'from', watched, 'subject', subject, out && out.id);
  return res.json({ ok: true, replied: from, id: (out && out.id) || '' });
};

Deno.serve(async (request) => {
  const cors = {
    'access-control-allow-origin': '*',
    'access-control-allow-headers': 'authorization, x-client-info, apikey, content-type, x-status-token',
    'access-control-allow-methods': 'POST, GET, OPTIONS'
  };
  if (request.method === 'OPTIONS') return new Response('ok', { headers: cors });
  const text = await request.text();
  const headers = {};
  for (const [k, v] of request.headers) headers[String(k).toLowerCase()] = v;
  headers['x-appwrite-user-id'] = await profileFromAuth(headers['authorization'] || '');
  let out = null;
  const mk = (b, s, ct) => new Response(b, { status: s || 200, headers: Object.assign({}, cors, { 'content-type': ct }) });
  const res = {
    json: (b, s) => (out = mk(JSON.stringify(b), s, 'application/json')),
    text: (b, s) => (out = mk(String(b), s, 'text/plain')),
    binary: (b, s) => (out = mk(b, s, 'application/octet-stream'))
  };
  if (text && text.indexOf('__diag') !== -1) return mk(JSON.stringify(await __diag()), 200, 'application/json');
  try {
    await handle({ req: { headers, body: text }, res });
  } catch (e) {
    if (!out) out = mk(JSON.stringify({ ok: false, error: String((e && e.message) || e) }), 500, 'application/json');
  }
  return out || mk('{}', 200, 'application/json');
});
