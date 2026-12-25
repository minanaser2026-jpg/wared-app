import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

import 'package:wared/data/db.dart';
import 'package:wared/data/models.dart';
import 'package:wared/data/repo.dart';
import 'package:wared/sync/engine.dart';
import 'package:wared/sync/firestore_remote.dart';
import 'package:wared/sync/handlers.dart';
import 'package:wared/sync/models.dart';
import 'package:wared/sync/outbox.dart';

/// جهاز واحد بيعمل فاتورة offline وبعدين يزامنها على Firestore.
/// الـjob بيتشغل مرتين (A و B) على محاكيين مختلفين، وبعدهم job تحقق.
const email = String.fromEnvironment('SYNC_EMAIL');
const password = String.fromEnvironment('SYNC_PASSWORD');
const letter = String.fromEnvironment('DEVICE_LETTER', defaultValue: 'A');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('جهاز $letter: فاتورة offline ثم مزامنة', (t) async {
    expect(email.isNotEmpty && password.isNotEmpty, isTrue,
        reason: 'لازم SYNC_EMAIL و SYNC_PASSWORD');

    await Firebase.initializeApp();
    UserCredential cred;
    try {
      cred = await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      // ignore: avoid_print
      print('SYNC> sign-in failed: ${e.code} — بحاول أنشئ الحساب');
      const retryable = {
        'user-not-found',
        'invalid-credential',
        'invalid-login-credentials',
        'wrong-password',
      };
      if (!retryable.contains(e.code)) {
        // ignore: avoid_print
        print('SYNC> FATAL auth error: ${e.code} ${e.message}');
        rethrow;
      }
      try {
        cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
        // ignore: avoid_print
        print('SYNC> account created');
      } on FirebaseAuthException catch (e2) {
        // ignore: avoid_print
        print('SYNC> create failed: ${e2.code} ${e2.message}');
        rethrow;
      }
    }
    final uid = cred.user!.uid;
    // ignore: avoid_print
    print('SYNC> signed in as $uid (device $letter)');

    // قاعدة محلية فاضية = جهاز جديد
    final dbPath = p.join(await getDatabasesPath(), 'wared-sync-$letter.db');
    await deleteDatabase(dbPath);
    final db = await Db.open(path: dbPath);
    await db.insert('sync_state', {
      'id': 1,
      'device_id': 'device-$letter',
      'device_series': letter,
      'last_hlc': 0,
    });

    final store = await Repo.loadStore(db);
    store.name = 'محل اختبار المزامنة';
    final hlc = Hlc(0);
    final outbox = Outbox(db);
    final engine = SyncEngine(
      db: db,
      remote: FirestoreRemote(FirebaseFirestore.instance, uid),
      outbox: outbox,
      hlc: hlc,
      handlers: defaultHandlers(),
    )
      ..deviceId = 'device-$letter'
      ..series = letter;
    final repo = Repo(db, store)..sync = engine;

    await (engine.remote as FirestoreRemote).ensureStore(uid);

    // ١) شغل offline: صنف + فاتورة (بدون أي مزامنة)
    await repo.saveItem(Item(id: 0, name: 'صنف $letter', sellPrice: 2500, stock: 10, unit: 'كجم'));
    final items = await db.query('items');
    final itemId = items.first['id'] as int;
    final inv = await repo.createInvoice(InvoiceDraft(
      lines: [InvoiceLine(itemId: itemId, name: 'صنف $letter', qty: 2, unitPrice: 2500)],
    ));
    // ignore: avoid_print
    print('SYNC> offline invoice $letter-${inv.seq} total=${inv.total}');

    final pendingBefore = await outbox.pendingCount();
    expect(pendingBefore, greaterThanOrEqualTo(2), reason: 'الـoutbox لازم يكون فيه عمليات');

    // ٢) النت رجع: مزامنة
    final r1 = await engine.sync();
    // ignore: avoid_print
    print('SYNC> push #1: $r1');

    // ٣) مزامنة تانية (لازم ما تعملش تكرار)
    final r2 = await engine.sync();
    // ignore: avoid_print
    print('SYNC> push #2: $r2');

    final after = await db.query('invoices');
    // الجهاز التاني ممكن يكون زامن قبلي، فأنا بشوف فاتورته كمان — ده صح.
    final mine = after
        .where((r) => (r['uid'] as String?)?.startsWith('device-$letter-') ?? false)
        .toList();
    expect(mine.length, 1, reason: 'فاتورتي أنا مرة واحدة بالظبط');
    final uids = after.map((r) => r['uid']).toList();
    expect(uids.toSet().length, uids.length, reason: 'مفيش فاتورة مكررة بنفس الهوية');
    // ignore: avoid_print
    print('SYNC> invoices locally=${after.length} mine=${mine.length} uids=${uids.toSet().length}');
    expect(await outbox.pendingCount(), 0, reason: 'مفيش عمليات معلقة بعد المزامنة');
    expect(r2.pulled, 0, reason: 'المزامنة التانية ما بتسحبش حاجة جديدة');

    // ٤) الخلاصة للـjob اللي بيتحقق
    // ignore: avoid_print
    print('SYNC-DONE> device=$letter uid=$uid invoice=${letter}-${inv.seq} '
        'pushed=${r1.pushed} pulled=${r1.pulled} applied=${r1.applied}');
  });
}
