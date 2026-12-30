import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/disposable_email.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الإيميلات المؤقتة بتترفض والباقي بيعدي', () async {
    await DisposableEmail.ensureLoaded();
    // من القائمة المعروفة
    expect(DisposableEmail.isDisposable('x@temp-mail.org'), isTrue);
    expect(DisposableEmail.isDisposable('x@guerrillamail.com'), isTrue);
    expect(DisposableEmail.isDisposable('x@10minutemail.com'), isTrue);
    // نطاق فرعي لنطاق مؤقت
    expect(DisposableEmail.isDisposable('x@mail.temp-mail.org'), isTrue);
    // بريد عادي
    expect(DisposableEmail.isDisposable('mina@gmail.com'), isFalse);
    expect(DisposableEmail.isDisposable('owner@wared.app'), isFalse);
    // مدخلات غلط ما تكسرش
    expect(DisposableEmail.isDisposable(''), isFalse);
    expect(DisposableEmail.isDisposable('nope'), isFalse);
  });
}
