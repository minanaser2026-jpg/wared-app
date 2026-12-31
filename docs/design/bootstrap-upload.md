# رفع أول مرة (bootstrap upload)

## المشكلة اللي بيحلها

`SyncEngine.sync()` بيدفع اللي في الـ`outbox` بس. والـ`outbox` بيتملا من
`SyncEngine.record()`، و`Repo` بينده عليها **بس** لما `repo.sync != null`.
يعني أي صف اتكتب والتطبيق مش مربوط بالسحابة عمره ما بيدخل الطابور، وأول ما
المستخدم يسجّل دخول بيلاقي طابور فاضي: المزامنة بتقول «تمت» ومكنتش رفعت حاجة.

ده اللي حصل عند مينا: مستند المحل و`members/{uid}` اتعملوا وقت الدخول
(`ensureStore`)، ومفيش ولا مستند `sync_ops` واحد، ومفيش فاتورة ولا صنف ولا
عميل في السحابة خالص.

## الهدف

أول دخول ناجح لمحل نسخته السحابية فاضية: نرفع كل صف محلي عمره ما اتزامن، مرة
واحدة، بالشكل اللي نفس الحفظ العادي كان هيرفعه.

## شكل العملية (مهم)

العمليات مش صفوف خام. كل عملية بتحمل `handler` و`payload` مبني له، والـhandler
اللي على الجهاز التاني هو اللي بيطبّقها. لو رفعنا صفوف خام، الجهاز التاني مش
هيفهم حاجة.

الـhandlers الموجودة في `repo.dart`:

| الجدول | kind | handler |
| --- | --- | --- |
| stores | op | `store.save` |
| invoices | op | `invoice.issue` |
| payments | op | `payment.record` |
| stock_moves | op | `stock.move` |
| purchases | op | `purchase.save` |
| expenses | op | `expense.save` |
| shifts | op | `shift.start` / `shift.close` |
| items / customers / suppliers | upsert | — (صف مباشر) |

**قاعدة التنفيذ:** لكل كيان، بناء الـpayload بيتنقل من دالة الحفظ لدالة واحدة
(`payloadFor...`) بينده عليها الاتنين: الحفظ العادي والـbootstrap. ممنوع نسخة
تانية من نفس المنطق، عشان ما يحصلش انحراف بين الاتنين.

## الـop id الثابت (idempotency)

`bootstrap-<rowUid>` بدل `'$deviceId-${hlc.next()}'`. الإدخال في `outbox`
بـ`ConflictAlgorithm.ignore`، فإعادة التشغيل بنفس المعرّف = no-op. الـhlc
بيتقدّم عادي عشان الترتيب يفضل صح.

## الدفع والتأكيد

1. نجمع الصفوف اللي `uid` بتاعها موجود والـ`outbox` مفيهاش عملية ليها.
2. ترتيب من الأقدم للأحدث (`created_at` ثم `id`).
3. دفع على دفعات (`kBatch = 50`)، وبعد كل دفعة تأكيد من Firestore.
4. الصف مايتعلمش «اتزامن» غير بعد ما الدفعة تنجح. أي فشل: نوقف، الباقي يفضل
   في الطابور بـ`pushed = 0`، ونعرض للمستخدم إن الرفع وقف وأن اللي اترفع
   اتسجل.
5. شريط تقدم عربي بسيط: «تم رفع ١٢٣ من ٤٥٠» — ده أول مرة بياناته تسيب
   التليفون، ولازم يشوف اللي بيحصل.

## شرط التشغيل

- المحل مربوط بنفس الحساب (`stores.cloud_uid` == uid المسجّل). لو مختلف، الـ
  guard بيمنع، والـbootstrap مايشتغلش خالص.
- النسخة السحابية فاضية: صفر مستندات في `sync_ops` للمحل ده. لو فيها أي حاجة،
  مانرفعش تلقائي (خطر تكرار) — نسيبها لمسار المزامنة العادي.

## الإثبات المطلوب قبل أي إصدار

جهاز فيه صفوف محلية اتعملت والمحرك مش مربوط، وبعدها تسجيل دخول:

- السحابة فيها كل صف بالظبط مرة واحدة.
- الصفوف المحلية بقت متعلّمة كـ synced.
- تشغيل الرفع تاني مابيزودش ولا مستند.

## مفاتيح الـpayload لكل كيان (منقولة من مسار الحفظ في repo.dart)

- `store.save`: كل أعمدة `stores` ما عدا `cloud_uid`, `owner_pin_hash`,
  `owner_pin_salt`, `owner_pin_attempts`, `owner_pin_locked_until`؛ زائد
  `handler`, `uid`.
- `invoice.issue`: `handler`, `uid`, `series`, `seq`, `customer_uid`,
  `customer_id`, `discount`, `discount_type`, `discount_value`,
  `customer_name`, `issued_at`, `subtotal`, `tax`, `total`, `tax_rate`,
  `tax_inclusive`, `paid`, `status`, `payment_method`, `lines[]`
  (`item_uid`, `item_id`, `name`, `qty`, `unit_price`, `line_total`).
  ملاحظة: `discount*` و`series` مش مخزّنين في جدول `invoices`، فالرفع الأول
  بيبعت `0` / سلسلة الجهاز، والإجمالي هو الحكم.
- `payment.record`: `handler`, `uid`, `customer_uid`, `invoice_uid`,
  `customer_id`, `invoice_id`, `amount`, `method`, `paid_at`.
- `stock.move`: `handler`, `item_uid`, `item_id`, `delta`, `reason`, `note`
  (والـ`rowId` = `<itemUid>-<at>`).
- `expense.save`: `handler`, `uid`, `category`, `amount`, `paid_at`, `method`,
  `note`.
- `shift.start`: `handler`, `uid`, `opened_at`, `opening_cash`, `cashier`, `note`.
- `shift.close`: `handler`, `uid`, `closed_at`, `counted_cash`, `expected_cash`.
- `purchase.save`: `handler`, `uid`, `supplier`, `at`, `total`, `paid`,
  `method`, `note`, `lines[]` (`item_uid`, `name`, `qty`, `unit_cost`).
- `items` / `customers` / `suppliers`: kind `upsert`، والـpayload هو الصف نفسه
  (بنفس أعمدة الجدول) — بيتطبّق كصف عند الطرف التاني.

## حاجات لازم تتأكد قبل الإصدار

- `invoice.issue` بقى بيقرا `issued_at` من الـpayload (commit b8835ae) — الرفع
  الأول بيعتمد عليه وإلا كل الفواتير بتاخد تاريخ النهاردة.
- أي جدول فيه `deleted_at` مش NULL لازم يتبعت `delete` بدل `upsert`، وإلا
  الصفوف الممسوحة ترجع في السحابة.
