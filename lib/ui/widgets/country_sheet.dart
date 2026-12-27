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
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final cs in kCountries)
                  SRow(
                    leading: FlagBadge(code: cs.code),
                    title: cs.name,
                    subtitle: '${cs.currencySymbol} · ${cs.vatLabel}',
                    trailing:
                        app.store.country == cs.code ? WSym('check', size: 22, color: p.ok) : null,
                    onTap: () async {
                      app.store.country = cs.code;
                      await app.updateStore(app.store);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
