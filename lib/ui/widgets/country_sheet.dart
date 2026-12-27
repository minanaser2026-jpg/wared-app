import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/countries.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../../services/system_insets.dart';
import '../widgets.dart';

/// علم الدولة كأصل حقيقي (PNG في assets/flags) — مش إيموجي ومش أيقونة كرة أرضية.
class FlagBadge extends StatelessWidget {
  final String code; // eg, sa, ...
  final double width;
  const FlagBadge({super.key, required this.code, this.width = 34});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final h = width * 2 / 3; // الأعلام ٣:٢
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: T.hair(p.brightness)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/flags/$code.png',
        width: width,
        height: h,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Container(
          color: p.surf2,
          child: Center(child: WSym('public', size: 16, color: p.ink3)),
        ),
      ),
    );
  }
}

/// قايمة الدول نفسها — مفصولة عن الشيت عشان تتّرسم زي ما هي في التطبيق بالظبط
/// (نفس الصفوف ونفس الاتجاه) من غير أي إعادة تركيب.
class CountryList extends StatelessWidget {
  final String selected;
  final ValueChanged<String>? onPick;
  const CountryList({super.key, required this.selected, this.onPick});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return ListView(
      shrinkWrap: true,
      children: [
        for (final cs in kCountries)
          if (cs.code == selected)
            // الدولة المختارة: الصف كله ليه حالة اختيار خفيفة بلون التطبيق،
            // والعلامة الصح صغيرة وهاديّة في آخره.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: p.acc.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(T.rBtnSm),
              ),
              child: SRow(
                leading: FlagBadge(code: cs.code),
                title: cs.name,
                subtitle: '${cs.currencySymbol} · ${cs.vatLabel}',
                trailing: WSym('check', size: 16, color: p.acc),
                onTap: onPick == null ? null : () => onPick!(cs.code),
              ),
            )
          else
            SRow(
              leading: FlagBadge(code: cs.code),
              title: cs.name,
              subtitle: '${cs.currencySymbol} · ${cs.vatLabel}',
              onTap: onPick == null ? null : () => onPick!(cs.code),
            ),
      ],
    );
  }
}

/// شيت «الدولة والعملة» — كل صف فيه علم الدولة بدل أيقونة الكرة الأرضية.
class CountrySheet extends StatelessWidget {
  const CountrySheet({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = Pal.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + SystemInsets.bottomOf(context)),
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
            child: CountryList(
              selected: app.store.country,
              onPick: (code) async {
                app.store.country = code;
                await app.updateStore(app.store);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ),
        ],
      ),
    );
  }
}
