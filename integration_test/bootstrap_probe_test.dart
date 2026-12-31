import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wared/app.dart';
import 'package:wared/main.dart' as app;

/// إثبات الرفع الأول على السحابة الحقيقية:
/// صفوف بتتعمل والمحرك مش مربوط، وبعدها تسجيل دخول، وبعدها رفع، وبعدها
/// نتأكد إن كل صف وصل مرة واحدة بالظبط وإن إعادة الرفع ما بتزوّدش حاجة.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('رفع أول حقيقي: الصفوف المحلية توصل للسحابة مرة واحدة', (t) async {
    app.main();
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();

    final state = AppScope.of(t.element(find.byType(Scaffold).first));
    final c = state.sync;
    final db = state.db!;

    // ١) صفوف محلية والمحرك مش مربوط — بنكتب في القاعدة مباشرة من غير Repo،
    //    فمفيش أي عملية بتتسجل في الطابور. ده بالظبط حال تليفون مستخدم
    //    التطبيق قبل ما يسجّل دخول.
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final itemUid = 'probe-items-$stamp';
    final custUid = 'probe-customers-$stamp';
    final invUid = 'probe-invoices-$stamp';
    final itemId = await db.insert('items', {
      'uid': itemUid,
      'name': 'صنف إثبات',
      'sell_price': 2500,
      'stock': 5,
      'created_at': '2026-11-01T10:00:00.000',
    });
    final custId = await db.insert('customers', {
      'uid': custUid,
      'name': 'عميل إثبات',
      'created_at': '2026-11-01T10:00:00.000',
    });
    final invId = await db.insert('invoices', {
      'uid': invUid,
      'seq': 900 + (stamp % 90),
      'customer_id': custId,
      'customer_name': 'عميل إثبات',
      'issued_at': '2026-11-02T09:15:00.000',
      'subtotal': 5000,
      'tax': 0,
      'total': 5000,
      'paid': 5000,
      'status': 'paid',
    });
    await db.insert('invoice_lines', {
      'invoice_id': invId,
      'item_id': itemId,
      'name': 'صنف إثبات',
      'qty': 2,
      'unit_price': 2500,
      'line_total': 5000,
    });
    final localRows = await db.rawQuery('SELECT COUNT(*) AS n FROM outbox');
    debugPrint('BOOT-OPS-BEFORE> ${localRows.first['n']}');

    // ٢) حساب جديد على المشروع الحقيقي
    final mail = 'boot.$stamp@waredproof.com';
    const pass = 'Wared!2026probe';
    final created = await c.signUp(mail, pass);
    debugPrint('BOOT-SIGNUP> $created');
    await t.pump(const Duration(seconds: 3));
    debugPrint('BOOT-EMAIL> ${c.email}');

    // ٣) عدّاد الصفوف اللي هيترفع
    final rows = await c.loadBootstrapRows();
    debugPrint('BOOT-ROWS> $rows');

    // ٤) الرفع
    await c.runBootstrap();
    await t.pump(const Duration(seconds: 2));
    debugPrint('BOOT-DONE> ${c.bootstrapDone}/${c.bootstrapTotal}');
    debugPrint('BOOT-MSG> ${c.bootstrapMessage}');

    // ٥) السحابة: كام عملية وصلت، وهل الفاتورة بتاريخها
    final authUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final ops = await FirebaseFirestore.instance
        .collection('stores')
        .doc(authUid)
        .collection('sync_ops')
        .get();
    debugPrint('BOOT-CLOUD> ${ops.docs.length}');
    var invoices = 0;
    var issuedAt = '';
    for (final d in ops.docs) {
      final m = d.data();
      if (m['tbl'] == 'invoices') {
        invoices++;
        final p = m['payload'];
        if (p is Map) issuedAt = (p['issued_at'] ?? '').toString();
      }
    }
    debugPrint('BOOT-CLOUD-INVOICES> $invoices ISSUED_AT> $issuedAt');

    // ٦) تشغيل تاني: ما بيزوّدش ولا عملية
    await c.runBootstrap();
    await t.pump(const Duration(seconds: 2));
    final ops2 = await FirebaseFirestore.instance
        .collection('stores')
        .doc(authUid)
        .collection('sync_ops')
        .get();
    debugPrint('BOOT-CLOUD2> ${ops2.docs.length}');
    debugPrint('BOOT-PENDING> ${c.pending}');

    debugPrint('BOOT-PROBE-DONE');
    app.walkSemantics?.dispose();
    app.walkSemantics = null;
  });
}
