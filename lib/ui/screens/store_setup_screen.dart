import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../app.dart';
import '../../core/tax.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';

/// ٦.٢٨ بيانات المحل
class StoreSetupScreen extends StatefulWidget {
  final bool firstRun;
  const StoreSetupScreen({super.key, this.firstRun = false});
  @override
  State<StoreSetupScreen> createState() => _StoreSetupScreenState();
}

class _StoreSetupScreenState extends State<StoreSetupScreen> {
  late final TextEditingController name;
  late final TextEditingController phone;
  late final TextEditingController address;
  late final TextEditingController vat;
  String business = 'بقالة';
  String? logoPath;
  bool taxInclusive = true;
  int paperMm = 80;
  static const types = ['بقالة', 'صيدلية', 'ملابس', 'مطعم', 'قطع غيار', 'أخرى'];

  @override
  void initState() {
    super.initState();
    final s = AppScope.of(context).store;
    name = TextEditingController(text: s.name);
    phone = TextEditingController(text: s.phone);
    address = TextEditingController(text: s.address);
    vat = TextEditingController(text: s.vatNumber);
    if (s.businessType.isNotEmpty) business = s.businessType;
    logoPath = (s.logoPath != null && s.logoPath!.isNotEmpty) ? s.logoPath : null;
    taxInclusive = s.taxInclusive;
    paperMm = s.paperMm;
    // الزر بيتفعّل أول ما الاسم يتكتب — من غير كده بيفضل مقفول لأن الشاشة مش بتتبني تاني
    name.addListener(() => setState(() {}));
    vat.addListener(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    final prof = app.profile;
    final vatOk = vat.text.trim().isEmpty || TaxEngine.validVat(vat.text, prof);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  WHeader(
                    title: 'بيانات المحل',
                    subtitle: widget.firstRun ? 'تظهر على الفواتير والإيصالات' : 'يمكن تعديلها لاحقًا',
                    back: !widget.firstRun,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Row(
                        children: [
                          InkWell(
                            key: const Key('btn_store_logo'),
                            onTap: _pickLogo,
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: p.surf2,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: T.hair(p.brightness)),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: (logoPath != null && File(logoPath!).existsSync())
                                  ? Image.file(File(logoPath!),
                                      width: 64, height: 64, fit: BoxFit.cover)
                                  : Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        WSym('add_photo_alternate', size: 24, color: p.ink3),
                                        const SizedBox(height: 2),
                                        Text('الشعار', style: ts(10, 600, p.ink3)),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('اسم المحل', style: ts(12, 600, p.ink3)),
                                TextField(
                                  controller: name,
                                  onChanged: (_) => setState(() {}),
                                  style: ts(16, 700, p.ink),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    contentPadding: EdgeInsets.only(top: 4, bottom: 2),
                                    border: InputBorder.none,
                                    hintText: 'اكتب اسم المحل',
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text('يظهر على الفواتير والإيصالات',
                                    style: ts(11, 500, p.ink3)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      child: Column(
                        children: [
                          TextField(
                            controller: phone,
                            keyboardType: TextInputType.phone,
                            textDirection: TextDirection.ltr,
                            style: ts(15, 600, p.ink),
                            decoration: InputDecoration(
                              labelText: 'رقم الهاتف',
                              labelStyle: ts(12, 600, p.ink3),
                              border: InputBorder.none,
                            ),
                          ),
                          const WDivider(),
                          TextField(
                            controller: address,
                            style: ts(15, 600, p.ink),
                            decoration: InputDecoration(
                              labelText: 'العنوان',
                              labelStyle: ts(12, 600, p.ink3),
                              border: InputBorder.none,
                            ),
                          ),
                          const WDivider(),
                          TextField(
                            controller: vat,
                            textDirection: TextDirection.ltr,
                            onChanged: (_) => setState(() {}),
                            style: ts(15, 600, p.ink),
                            decoration: InputDecoration(
                              labelText: 'الرقم الضريبي (اختياري)',
                              helperText: vatOk
                                  ? null
                                  : prof.isEgypt
                                      ? 'الرقم الضريبي المصري ٩ أرقام'
                                      : 'الرقم الضريبي السعودي ١٥ رقمًا يبدأ بـ٣',
                              helperStyle: ts(11.5, 600, p.bad),
                              labelStyle: ts(12, 600, p.ink3),
                              border: InputBorder.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text('نوع النشاط', style: ts(19, 600, p.ink)),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final t in types)
                          GestureDetector(
                            onTap: () => setState(() => business = t),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: t == business ? p.acc : p.surf,
                                borderRadius: BorderRadius.circular(T.rPill),
                                border: t == business ? null : Border.all(color: T.hair(p.brightness)),
                              ),
                              child: Text(t, style: ts(12.5, 600, t == business ? p.accInk : p.ink2)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text('الفاتورة', style: ts(19, 600, p.ink)),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WCard(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('طريقة الضريبة', style: ts(12, 600, p.ink3)),
                          const SizedBox(height: 8),
                          WSeg(
                            items: const ['السعر شامل الضريبة', 'الضريبة تُضاف'],
                            index: taxInclusive ? 0 : 1,
                            onChanged: (i) => setState(() => taxInclusive = i == 0),
                          ),
                          const SizedBox(height: 14),
                          Text('عرض ورق الإيصال', style: ts(12, 600, p.ink3)),
                          const SizedBox(height: 8),
                          WSeg(
                            items: const ['٥٨ مم', '٨٠ مم'],
                            index: paperMm == 58 ? 0 : 1,
                            onChanged: (i) => setState(() => paperMm = i == 0 ? 58 : 80),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'الرقم الضريبي اختياري، وإدخاله يفعّل رمز التحقق على الإيصال.',
                      style: ts(11.5, 500, p.ink3),
                    ),
                  ),
                ],
              ),
            ),
            BottomBar(
              child: WBtn(
                widget.firstRun ? 'ابدأ' : 'حفظ البيانات',
                onPressed: (name.text.trim().isEmpty || !vatOk) ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// اختيار شعار المحل من صور الجهاز، ونسخه لمكان دائم داخل التطبيق
  /// (ملف المعرض بيبقى مؤقت، ولو اتشال الشعار بيختفي).
  Future<void> _pickLogo() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );
      if (picked == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final ext = p.extension(picked.path).isEmpty ? '.png' : p.extension(picked.path);
      final dest = File(p.join(dir.path, 'store_logo$ext'));
      await File(picked.path).copy(dest.path);
      if (!mounted) return;
      setState(() => logoPath = dest.path);
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('تعذّر اختيار الصورة')));
    }
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final s = app.store;
    s.name = name.text.trim();
    s.phone = phone.text.trim();
    s.address = address.text.trim();
    s.vatNumber = vat.text.trim();
    s.businessType = business;
    s.logoPath = logoPath;
    s.taxInclusive = taxInclusive;
    s.paperMm = paperMm;
    await app.updateStore(s);
    if (!mounted) return;
    if (widget.firstRun) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.of(context).pop();
    }
  }
}
