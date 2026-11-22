import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../store.dart';
import '../updater.dart';
import '../widgets/update_dialog.dart';
import 'edit_txn_page.dart';
import 'records_page.dart';
import 'settings_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _autoCheckUpdate();
  }

  Future<void> _autoCheckUpdate() async {
    try {
      final result = await checkForUpdate();
      if (result.update != null && mounted) {
        await showUpdateDialog(context, result.update!);
      }
    } catch (_) {}
  }

  void _shiftMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final pages = [
      RecordsPage(month: _month, onShiftMonth: _shiftMonth),
      const SettingsPage(),
    ];
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(child: pages[_tab]),
        floatingActionButton: _tab == 1
            ? null
            : FloatingActionButton.extended(
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const EditTxnPage())),
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Records',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}

class MonthHeader extends StatefulWidget {
  final DateTime month;
  final ValueChanged<int> onShiftMonth;
  const MonthHeader({
    super.key,
    required this.month,
    required this.onShiftMonth,
  });

  @override
  State<MonthHeader> createState() => _MonthHeaderState();
}

class _MonthHeaderState extends State<MonthHeader> {
  bool _open = false;
  late int _year = widget.month.year;

  void _toggle() => setState(() {
    _open = !_open;
    _year = widget.month.year;
  });

  void _pick(int month) {
    final delta =
        (_year * 12 + month) - (widget.month.year * 12 + widget.month.month);
    setState(() => _open = false);
    if (delta != 0) widget.onShiftMonth(delta);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final m = widget.month;
    final now = DateTime.now();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: _toggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${monthNames[m.month - 1].substring(0, 3)} ${m.year}',
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Icon(_open ? Icons.arrow_drop_up : Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: () => setState(() => _year--),
                            icon: const Icon(Icons.arrow_left),
                          ),
                          Text(
                            '$_year',
                            style: text.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _year++),
                            icon: const Icon(Icons.arrow_right),
                          ),
                        ],
                      ),
                      GridView.count(
                        crossAxisCount: 4,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 2.4,
                        children: [
                          for (var i = 1; i <= 12; i++)
                            _year == m.year && i == m.month
                                ? FilledButton(
                                    style: FilledButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                    ),
                                    onPressed: () => _pick(i),
                                    child: Text(
                                      monthNames[i - 1].substring(0, 3),
                                    ),
                                  )
                                : OutlinedButton(
                                    style: _year == now.year && i == now.month
                                        ? OutlinedButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            foregroundColor:
                                                scheme.onTertiaryContainer,
                                            backgroundColor:
                                                scheme.tertiaryContainer,
                                            side: BorderSide(
                                              color: scheme.tertiaryContainer,
                                            ),
                                          )
                                        : OutlinedButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            foregroundColor: scheme.onSurface,
                                          ),
                                    onPressed: () => _pick(i),
                                    child: Text(
                                      monthNames[i - 1].substring(0, 3),
                                    ),
                                  ),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
