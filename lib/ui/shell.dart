import 'package:flutter/material.dart';
import '../app.dart';
import '../theme/tokens.dart';
import 'screens/home_screen.dart';
import 'screens/invoices_screen.dart';
import 'screens/items_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/store_setup_screen.dart';
import 'widgets.dart';

class Shell extends StatefulWidget {
  final int initial;
  const Shell({super.key, this.initial = 0});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late int _i = widget.initial;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AppScope.of(context).store.name.isEmpty) {
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const OnboardingScreen()));
      }
    });
  }

  void go(int i) => setState(() => _i = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onNavigate: go),
      InvoicesScreen(onNavigate: go),
      const SizedBox.shrink(),
      ItemsScreen(onNavigate: go),
      const ReportsScreen(),
    ];
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _i == 2 ? 0 : _i, children: pages),
      bottomNavigationBar: NavBar(index: _i, onTap: go),
    );
  }
}

class NavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const NavBar({super.key, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final items = [
      ('home', 'الرئيسية'),
      ('receipt_long', 'الفواتير'),
      ('', ''),
      ('inventory_2', 'الأصناف'),
      ('monitoring', 'التقارير'),
    ];
    return Padding(
      padding: EdgeInsets.only(left: 14, right: 14, bottom: MediaQuery.of(context).padding.bottom + 10),
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: BorderRadius.circular(T.rNav),
          border: Border.all(color: T.hair(p.brightness)),
          boxShadow: const [
            BoxShadow(color: Color(0x0F0B1220), offset: Offset(0, 2), blurRadius: 6),
            BoxShadow(color: Color(0x660B1220), offset: Offset(0, 22), blurRadius: 44, spreadRadius: -28),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < items.length; i++)
              if (i == 2)
                // التحريك بره الـGestureDetector: لو جواه، منطقة اللمس والـsemantics
                // بتفضل في مكانها الأصلي والرسم بس هو اللي بيتحرك (٢١ بكسل على 1080).
                Transform.translate(
                  offset: const Offset(0, -8),
                  child: GestureDetector(
                    key: const Key('nav_tab_2'),
                    onTap: () => onTap(2),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: p.acc,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.surf, width: 3),
                        boxShadow: const [
                          BoxShadow(color: Color(0x552549FF), offset: Offset(0, 6), blurRadius: 16, spreadRadius: -6)
                        ],
                      ),
                      child: Center(child: WSym('add', size: 22, color: p.accInk)),
                    ),
                  ),
                )
              else
                Expanded(
                  child: GestureDetector(
                    key: Key('nav_tab_$i'),
                    onTap: () => onTap(i),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        WSym(items[i].$1,
                            size: 24, color: i == index ? p.acc : p.ink3, fill: i == index ? 1 : 0),
                        const SizedBox(height: 3),
                        Text(items[i].$2,
                            style: TextStyle(
                                fontSize: 10.5,
                                fontFamily: 'Rubik',
                                fontWeight: FontWeight.w600,
                                color: i == index ? p.acc : p.ink3)),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
