import 'package:material_ui/material_ui.dart';

import '../models/txn.dart';
import '../store.dart';
import 'home_shell.dart';
import 'records_page.dart' show signColor;

class StatsPage extends StatefulWidget {
  final DateTime month;
  final ValueChanged<int> onShiftMonth;
  const StatsPage({super.key, required this.month, required this.onShiftMonth});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  TxnType _type = TxnType.expense;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final totals = <(TxnType, String), double>{};
    for (final t in store.txnsInMonth(widget.month)) {
      if (t.type != _type) continue;
      final signed = t.type == TxnType.income ? t.amount : -t.amount;
      final key = (t.type, t.category);
      totals[key] = (totals[key] ?? 0) + signed;
    }
    final total = totals.values.fold<double>(0, (s, v) => s + v);
    final scale = totals.values.fold<double>(0, (s, v) => s + v.abs());
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final text = Theme.of(context).textTheme;

    return Column(
      children: [
        MonthHeader(month: widget.month, onShiftMonth: widget.onShiftMonth),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SegmentedButton<TxnType>(
            segments: const [
              ButtonSegment(value: TxnType.expense, label: Text('Expense')),
              ButtonSegment(value: TxnType.income, label: Text('Income')),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
        ),
        Text('Total', style: text.labelLarge),
        Text(
          formatMoney(total.abs()),
          style: text.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: signColor(context, total),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: Text(
                    'No data',
                    style: TextStyle(color: Theme.of(context).colorScheme.outline),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: entries.length,
                  itemBuilder: (context, i) {
                    final e = entries[i];
                    final cat = categoryOf(e.key.$1, e.key.$2);
                    final ratio = scale == 0 ? 0.0 : e.value.abs() / scale;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: Colors.transparent,
                            child: Icon(cat.icon, color: Theme.of(context).colorScheme.onSurface, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(cat.name, style: text.titleSmall),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${(ratio * 100).toStringAsFixed(1)}%',
                                      style: text.labelMedium?.copyWith(
                                        color: Theme.of(context).colorScheme.outline,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      formatMoney(e.value.abs()),
                                      style: text.titleSmall?.copyWith(
                                        color: signColor(context, e.value),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: ratio,
                                    minHeight: 8,
                                    color: Theme.of(context).colorScheme.onSurface,
                                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class StatsScreen extends StatefulWidget {
  final DateTime initialMonth;
  const StatsScreen({super.key, required this.initialMonth});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late DateTime _month = widget.initialMonth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stats')),
      body: SafeArea(
        child: StatsPage(
          month: _month,
          onShiftMonth: (d) =>
              setState(() => _month = DateTime(_month.year, _month.month + d)),
        ),
      ),
    );
  }
}
