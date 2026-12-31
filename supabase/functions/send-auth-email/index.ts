// دالة Supabase Edge: تبعت رسالة تأكيد الإيميل (أو استعادة كلمة السر) بالعربي
// من نطاقنا، بدل قالب فايربيز المقفول.
//
// المفاتيح كلها في أسرار الدالة فقط:
//   FIREBASE_SA  = محتوى ملف حساب الخدمة لمشروع wared-3be7d (JSON كنص واحد)
//   RESEND_KEY   = مفتاح Resend
//   FROM         = "وارد ون <noreply@remixofficial.online>"
//   PROJECT_ID   = wared-3be7d  (افتراضي)
//   ACTION_URL   = https://remixofficial.online/auth/action
//
// الطلب:  POST { "email": "...", "mode": "verify" | "reset" }
// الرد:   { "sent": true } أو { "sent": false, "error": "..." }
// الرابط ما بيرجعش للعميل أبداً — بيتبعت في البريد بس.

const PROJECT_ID = Deno.env.get('PROJECT_ID') ?? 'wared-3be7d';
const ACTION_URL = Deno.env.get('ACTION_URL') ?? 'https://remixofficial.online/auth/action';
const FROM = Deno.env.get('FROM') ?? 'وارد ون <noreply@remixofficial.online>';
const RESEND_KEY = Deno.env.get('RESEND_KEY') ?? '';
const SA_JSON = Deno.env.get('FIREBASE_SA') ?? '';

type Mode = 'verify' | 'reset';

function b64url(bytes: Uint8Array): string {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function b64urlStr(str: string): string {
  return b64url(new TextEncoder().encode(str));
}

/// توقيع JWT بمفتاح حساب الخدمة، وتبديله بـ access token لجوجل.
async function accessToken(sa: { client_email: string; private_key: string }): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = b64urlStr(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64urlStr(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/identitytoolkit https://www.googleapis.com/auth/firebase',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    'pkcs8',
    der,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(`${header}.${claims}`)),
  );
  const jwt = `${header}.${claims}.${b64url(sig)}`;
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });
  const data = await res.json();
  if (!data.access_token) throw new Error('token: ' + JSON.stringify(data).slice(0, 200));
  return data.access_token as string;
}

/// بيولّد رابط الإجراء من فايربيز نفسها (returnOobLink) — الرابط ده هو اللي
/// بيخلي الحساب يتأكد فعلاً في فايربيز لما المستخدم يدوس عليه.
async function oobLink(token: string, email: string, mode: Mode): Promise<string> {
  const body = {
    requestType: mode === 'reset' ? 'PASSWORD_RESET' : 'VERIFY_EMAIL',
    email,
    returnOobLink: true,
    continueUrl: ACTION_URL,
  };
  const res = await fetch(
    `https://identitytoolkit.googleapis.com/v1/projects/${PROJECT_ID}/accounts:sendOobCode`,
    {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    },
  );
  const data = await res.json();
  if (!data.oobLink) throw new Error('oob: ' + JSON.stringify(data).slice(0, 200));
  return data.oobLink as string;
}

function html(mode: Mode, link: string): string {
  const title = mode === 'reset' ? 'استعادة كلمة السر' : 'تأكيد البريد الإلكتروني';
  const line = mode === 'reset'
    ? 'وصلنا طلب لإعادة تعيين كلمة السر لحسابك في وارد ون. اضغط الزر تحت واختار كلمة سر جديدة.'
    : 'أهلاً بك في وارد ون. اضغط الزر تحت لتأكيد بريدك الإلكتروني وتشغيل حسابك.';
  const cta = mode === 'reset' ? 'تعيين كلمة سر جديدة' : 'تأكيد البريد';
  return `<!DOCTYPE html>
<html lang="ar" dir="rtl"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title}</title></head>
<body style="margin:0;padding:0;background:#0E1422;font-family:'Segoe UI',Tahoma,Arial,sans-serif">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#0E1422;padding:32px 16px">
<tr><td align="center">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#182236;border-radius:18px;padding:28px">
<tr><td style="text-align:right">
<div style="font-size:13px;color:#7B93FF;font-weight:700;letter-spacing:.5px">وارد ون</div>
<h1 style="margin:10px 0 0;font-size:21px;color:#F2F5FF">${title}</h1>
<p style="margin:14px 0 0;font-size:15px;line-height:1.9;color:#A9B4CC">${line}</p>
<table role="presentation" cellpadding="0" cellspacing="0" style="margin:24px 0"><tr>
<td style="background:#7B93FF;border-radius:12px">
<a href="${link}" style="display:inline-block;padding:14px 26px;font-size:16px;font-weight:700;color:#0E1422;text-decoration:none">${cta}</a>
</td></tr></table>
<p style="margin:0;font-size:12.5px;line-height:1.8;color:#A9B4CC">
لو الزر ما اشتغلش، انسخ الرابط ده وحطه في المتصفح:<br>
<span style="color:#7B93FF;word-break:break-all">${link}</span></p>
<p style="margin:18px 0 0;font-size:12px;line-height:1.8;color:#6C7793">
لو ما طلبتش الرسالة دي، اتجاهلها — الحساب ما بيتغيّرش من غير ضغطتك على الرابط.</p>
</td></tr></table>
</td></tr></table></body></html>`;
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response('method', { status: 405 });
  const json = (o: unknown, s = 200) =>
    new Response(JSON.stringify(o), { status: s, headers: { 'Content-Type': 'application/json' } });
  try {
    const { email, mode } = await req.json() as { email?: string; mode?: Mode };
    if (!email || !email.includes('@')) return json({ sent: false, error: 'email' }, 400);
    const m: Mode = mode === 'reset' ? 'reset' : 'verify';
    if (!SA_JSON || !RESEND_KEY) return json({ sent: false, error: 'not_configured' }, 500);

    const token = await accessToken(JSON.parse(SA_JSON));
    const link = await oobLink(token, email, m);

    const send = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: { Authorization: `Bearer ${RESEND_KEY}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        from: FROM,
        to: [email],
        subject: m === 'reset' ? 'استعادة كلمة السر — وارد ون' : 'تأكيد بريدك الإلكتروني — وارد ون',
        html: html(m, link),
        text: `${m === 'reset' ? 'استعادة كلمة السر' : 'تأكيد البريد'}: ${link}`,
      }),
    });
    const out = await send.json();
    if (!send.ok) return json({ sent: false, error: 'resend: ' + JSON.stringify(out).slice(0, 200) }, 502);
    return json({ sent: true, id: out.id ?? null });
  } catch (e) {
    return json({ sent: false, error: String(e).slice(0, 300) }, 500);
  }
});
