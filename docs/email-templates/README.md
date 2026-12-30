# قوالب بريد وارد ون

قوالب نصية جاهزة تُلصق في Firebase Console ← Authentication ← Templates ← Email address verification / Password reset.

- `ar-verification.txt` — رسالة تأكيد البريد.
- `ar-password-reset.txt` — رسالة إعادة تعيين كلمة المرور.

قواعد:
- كل النصوص عربية فصحى، بلا أي كلمة إنجليزية ظاهرة للمستخدم.
- `%LINK%` إلزامي: فايربيز يستبدله برابط الإجراء.
- رابط الإجراء مضبوط على `https://remixofficial.online/auth/action`.
- فايربيز لا يسمح بتنسيق HTML في القوالب على خطة Spark؛ التنسيق المرئي الكامل يحتاج إرسالاً من عندنا (خدمة بريد + دالة سحابية).
