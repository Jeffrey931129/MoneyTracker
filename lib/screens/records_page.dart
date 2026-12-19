import 'package:material_ui/material_ui.dart';

import '../models/txn.dart';
import '../store.dart';
import '../widgets/carrier.dart';
import 'edit_txn_page.dart';
import 'home_shell.dart';
import 'stats_page.dart';

class RecordsPage extends StatelessWidget {
  final DateTime month;
  final ValueChanged<int> onShiftMonth;
  const RecordsPage({super.key, required this.month, required this.onShiftMonth});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final txns = store.txnsInMonth(month);
    final income = txns
        .where((t) => t.type == TxnType.income)
        .fold<double>(0, (s, t) => s + t.amount);
    final expense = txns
        .where((t) => t.type == TxnType.expense)
        .fold<double>(0, (s, t) => s + t.amount);

    final groups = <DateTime, List<Txn>>{};
    for (final t in txns) {
      groups.putIfAbsent(DateTime(t.date.year, t.date.month, t.date.day), () => []).add(t);
    }
    for (final list in groups.values) {
      list.sort(compareByCategory);
    }

    return Column(
      children: [
        Stack(
          children: [
            MonthHeader(month: month, onShiftMonth: onShiftMonth),
            Positioned(
              top: 4,
              right: 8,
              child: IconButton(
                tooltip: 'Mobile barcode',
                icon: const Icon(Icons.qr_code_2),
                onPressed: () => showCarrier(context),
              ),
            ),
          ],
        ),
        _SummaryCard(month: month, balance: income - expense),
        Expanded(
          child: !store.txnsLoaded
              ? const Center(child: CircularProgressIndicator())
              : txns.isEmpty
              ? Center(
                  child: Text(
                    'No records this month',
                    style: TextStyle(color: Theme.of(context).colorScheme.outline),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    for (final entry in groups.entries) ...[
                      _DayHeader(date: entry.key, txns: entry.value),
                      for (final t in entry.value) _TxnTile(txn: t),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final DateTime month;
  final double balance;
  const _SummaryCard({required this.month, required this.balance});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Card(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        color: scheme.surfaceContainerHigh,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => StatsScreen(initialMonth: month)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Balance', style: text.labelMedium?.copyWith(color: scheme.outline)),
                Text(
                  formatMoney(balance.abs()),
                  style: text.titleLarge?.copyWith(
                    color: signColor(context, balance) ?? scheme.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color incomeColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF81C784)
        : const Color(0xFF2E7D32);

Color expenseColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFE57373)
        : const Color(0xFFC62828);

Color? signColor(BuildContext context, double v) {
  final units = (v * 10000).round();
  if (units > 0) return incomeColor(context);
  if (units < 0) return expenseColor(context);
  return null;
}

class _DayHeader extends StatelessWidget {
  final DateTime date;
  final List<Txn> txns;
  const _DayHeader({required this.date, required this.txns});

  @override
  Widget build(BuildContext context) {
    final net = txns.fold<double>(
      0,
      (s, t) => s + (t.type == TxnType.income ? t.amount : -t.amount),
    );
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.outline,
        );
    final line = Divider(
      height: 17,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        line,
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 24, 8),
          child: Row(
            children: [
              Text(formatDate(date), style: style),
              const Spacer(),
              Text(
                formatMoney(net.abs()),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: signColor(context, net),
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
        line,
      ],
    );
  }
}

class _TxnTile extends StatelessWidget {
  final Txn txn;
  const _TxnTile({required this.txn});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final cat = categoryOf(txn.type, txn.category);
    final isIncome = txn.type == TxnType.income;
    return _SwipeReveal(
      key: ValueKey(txn.id),
      id: txn.id,
      onDelete: () {
        store.delete(txn.id);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Deleted'),
              persist: false,
              duration: const Duration(seconds: 4),
              action: SnackBarAction(label: 'Undo', onPressed: () => store.upsert(txn)),
            ),
          );
      },
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.transparent,
          child: Icon(cat.icon, color: Theme.of(context).colorScheme.onSurface),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                txn.note.isEmpty ? cat.name : txn.note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (txn.recurringId != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.repeat, size: 16, color: Theme.of(context).colorScheme.outline),
            ],
          ],
        ),
        trailing: Text(
          formatMoney(txn.amount.abs()),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: signColor(context, isIncome ? txn.amount : -txn.amount),
                fontWeight: FontWeight.w600,
              ),
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => EditTxnPage(existing: txn)),
        ),
      ),
    );
  }
}

final _openTile = ValueNotifier<Object?>(null);

class _SwipeReveal extends StatefulWidget {
  final Object id;
  final Widget child;
  final VoidCallback onDelete;
  const _SwipeReveal({super.key, required this.id, required this.child, required this.onDelete});

  @override
  State<_SwipeReveal> createState() => _SwipeRevealState();
}

class _SwipeRevealState extends State<_SwipeReveal> with SingleTickerProviderStateMixin {
  static const _width = 88.0;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));

  @override
  void initState() {
    super.initState();
    _openTile.addListener(_onOtherOpened);
  }

  @override
  void dispose() {
    _openTile.removeListener(_onOtherOpened);
    _c.dispose();
    super.dispose();
  }

  void _onOtherOpened() {
    if (_openTile.value != widget.id && _c.value > 0) _c.animateTo(0);
  }

  void _close() {
    _c.animateTo(0);
    if (_openTile.value == widget.id) _openTile.value = null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Positioned.fill(
          child: Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: _width,
              child: Material(
                color: scheme.error,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    _c.value = 0;
                    _openTile.value = null;
                    widget.onDelete();
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.delete_outline, color: scheme.onError),
                      Text('Delete', style: TextStyle(color: scheme.onError)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _c,
          builder: (context, child) => Transform.translate(
            offset: Offset(-_width * _c.value, 0),
            child: GestureDetector(
              onTap: _c.value > 0 ? _close : null,
              onHorizontalDragStart: (_) => _openTile.value = widget.id,
              onHorizontalDragUpdate: (d) =>
                  _c.value = (_c.value - (d.primaryDelta ?? 0) / _width).clamp(0.0, 1.0),
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v < -300 || (v <= 300 && _c.value > 0.5)) {
                  _c.animateTo(1);
                } else {
                  _close();
                }
              },
              child: AbsorbPointer(absorbing: _c.value > 0, child: child),
            ),
          ),
          child: Material(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
