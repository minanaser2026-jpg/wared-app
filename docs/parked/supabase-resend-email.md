# مركون: مسار بريد التأكيد من عندنا (Supabase + Resend)

الحالة: مركون بقرار من الأب (2026-12-31). لا يُبنى الآن، ولا يُحذف.

## لماذا
فايربيز رافضة تعديل نص قوالب البريد على المشروع `wared-3be7d`:
- الكونسول: بانر «Email template updates are currently unavailable for this project».
- الـ API: `EMAIL_TEMPLATE_UPDATE_NOT_ALLOWED` على `verifyEmailTemplate` و `resetPasswordTemplate`.
- تعديل `senderDisplayName` مسموح (200)، وتعديل نص الرسالة ممنوع. و`callbackUri` متوقع أنه واقع تحت نفس المنع.
- المصدر: https://stackoverflow.com/questions/79979918/firebase-authentication-email-template-update-not-allowed-when-updating-custom

فالرسالة الافتراضية تبقى إنجليزية ورابطها على `https://wared-3be7d.firebaseapp.com/__/auth/action`.

## المسار البديل (لو احتجناه)
1. Supabase Edge Function على الخطة المجانية، في حساب مينا الموجود.
2. تستقبل بريد المستخدم، تولد رابط الإجراء بـ Firebase Admin SDK (`generateEmailVerificationLink` / `generatePasswordResetLink`) بمفتاح خدمة مشروع `wared-3be7d`.
3. تبعت رسالة HTML عربية بتصميم التطبيق عبر Resend من `noreply@remixofficial.online` (النطاق متحقق: SPF + DKIM `resend._domainkey` + `firebase1/2._domainkey`).
4. الرابط يفتح صفحتنا `https://remixofficial.online/auth/action` اللي تنادي `applyActionCode` وتعرض النتيجة بالعربي.
5. التكلفة: صفر على الحدود المجانية (Resend: 3,000 رسالة شهرياً / 100 يومياً).

## قواعد ثابتة
- مفتاح الخدمة في أسرار الدالة فقط: مش في التطبيق، مش في الريبو، مش في المحادثة.
- القوالب العربية الجاهزة: `docs/email-templates/ar-verification.html` و `ar-password-reset.html`.
- سكربت التطبيق عبر API: `docs/email-templates/apply_templates.py` (يفشل حالياً بالمنع أعلاه، ويفضل موجود للتوثيق).
