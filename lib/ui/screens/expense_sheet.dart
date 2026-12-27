import 'package:flutter/material.dart';
import '../../app.dart';
import '../../data/models.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../widgets.dart';
import '../../services/system_insets.dart';

Future<void> showExpenseSheet(BuildContext context) async {
  final p = Pal.of(context);
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + SystemInsets.bottomOf(context)),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
        ),
        child: const ExpenseForm(),
      ),
    ),
  );
}

class ExpenseForm extends StatefulWidget {
  const ExpenseForm({super.key});
  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  static const cats = ['بضاعة', 'إيجار', 'كهرباء', 'رواتب', 'نقل', 'أخرى'];
  String cat = 'بضاعة';
  final amount = TextEditingController();
  final note = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final app = AppScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('تسجيل مصروف', style: ts(19, 600, p.ink)),
        const SizedBox(height: 14),
        TextField(
          controller: amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          style: ts(22, 700, p.ink),
          decoration: InputDecoration(
            hintText: '0.00',
            suffixText: app.profile.currencySymbol,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(T.rField)),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in cats)
              GestureDetector(
                onTap: () => setState(() => cat = c),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c == cat ? p.acc : p.surf2,
                    borderRadius: BorderRadius.circular(T.rPill),
                  ),
                  child: Text(c, style: ts(12.5, 600, c == cat ? p.accInk : p.ink2)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: note,
          style: ts(14, 500, p.ink),
          decoration: InputDecoration(
            hintText: 'ملاحظة (اختياري)',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(T.rField)),
          ),
        ),
        const SizedBox(height: 16),
        WBtn('حفظ المصروف', onPressed: () async {
          final v = double.tryParse(amount.text.trim());
          if (v == null || v <= 0) return;
          await app.repo.saveExpense(Expense(
            storeId: app.store.id,
            category: cat,
            amount: (v * 100).round(),
            note: note.text.trim(),
          ));
          if (context.mounted) Navigator.of(context).pop();
        }),
        const SizedBox(height: 8),
      ],
    );
  }
}
