# send-auth-email

تبعت رسالة تأكيد الإيميل أو استعادة كلمة السر بالعربي من `noreply@remixofficial.online`،
لأن فايربيز رافضة تعديل نص القوالب على المشروع (`EMAIL_TEMPLATE_UPDATE_NOT_ALLOWED`).

## الأسرار (في Supabase فقط، مش في الريبو ولا التطبيق)
- `FIREBASE_SA` — محتوى ملف حساب الخدمة لمشروع `wared-3be7d` كـ JSON في سطر واحد.
- `RESEND_KEY` — مفتاح Resend.
- `FROM` — `وارد ون <noreply@remixofficial.online>`
- `ACTION_URL` — `https://remixofficial.online/auth/action` (الصفحة اللي بتنادي applyActionCode)
- `PROJECT_ID` — `wared-3be7d` (افتراضي)

## الطلب
```
POST /functions/v1/send-auth-email
{ "email": "user@example.com", "mode": "verify" }   // أو "reset"
```
الرد: `{"sent": true}`. الرابط ما بيرجعش في الرد أبداً.

## ليه الرابط من فايربيز
الرابط بيتولد من `accounts:sendOobCode` بـ `returnOobLink: true`، فالحساب بيتأكد
في فايربيز نفسها لما المستخدم يدوس، وصفحتنا بتعرض النتيجة بالعربي.
