import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wared/core/countries.dart';
import 'package:wared/theme/theme.dart';
import 'package:wared/theme/tokens.dart';
import 'package:wared/ui/widgets.dart';
import 'package:wared/ui/widgets/country_sheet.dart';

import 'golden_harness.dart';

/// معاينة تصميم شيت «الدولة والعملة» بالأعلام — مرسومة من ويدجت التطبيق نفسه
/// (SRow + FlagBadge) على مقاس جهاز المستخدم 364×789 نقطة. مش صورة من جهاز.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('preview country sheet with flags', (tester) async {
    await GoldenHarness.loadFonts();
    tester.view.physicalSize = const Size(364 * 3, 789 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      for (final cs in kCountries) {
        final img = AssetImage('assets/flags/${cs.code}.png');
        await precacheImage(img, tester.element(find.byType(Container).first));
      }
    });

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Rubik'),
      home: Builder(builder: (context) {
        final p = Pal(true);
        return Scaffold(
          backgroundColor: const Color(0xFF070B14),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              decoration: BoxDecoration(
                color: p.surf,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('الدولة والعملة', style: ts(19, 600, p.ink)),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final cs in kCountries)
                          SRow(
                            leading: FlagBadge(code: cs.code),
                            title: cs.name,
                            subtitle: '${cs.currencySymbol} · ${cs.vatLabel}',
                            trailing: cs.code == 'eg'
                                ? WSym('check', size: 22, color: p.ok)
                                : null,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    ));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/country_sheet_flags_preview.png'),
    );
  });
}
