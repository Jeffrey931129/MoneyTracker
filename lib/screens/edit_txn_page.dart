import 'package:material_ui/material_ui.dart';

import '../models/txn.dart';
import '../store.dart';
import '../widgets/calculator_keypad.dart';
import 'records_page.dart';
import 'recurring_page.dart';

class EditTxnPage extends StatefulWidget {
  final Txn? existing;
  final Txn? draft;
  final Recurring? rule;
  final bool recurring;
  const EditTxnPage({super.key, this.existing, this.draft, this.rule, this.recurring = false});

  @override
  State<EditTxnPage> createState() => _EditTxnPageState();
}

const _negativeError = "Amount can't be negative";

class _EditTxnPageState extends State<EditTxnPage> {
  late TxnType _type;
  late String _category;
  late DateTime _date;
  late String _expr;
  bool _autofilled = false;
  late final TextEditingController _note;
  final _noteFocus = FocusNode();
  String? _error;
  late int _day;

  bool get _isRule => widget.recurring || widget.rule != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing ?? widget.draft;
    final r = widget.rule;
    _type = r?.type ?? e?.type ?? TxnType.expense;
    _category = r?.category ?? e?.category ?? categoriesFor(_type).first.name;
    _date = e?.date ?? DateTime.now();
    _day = r?.day ?? DateTime.now().day;
    final amount = r?.amount ?? e?.amount;
    _expr = amount == null ? '' : amountText(amount);
    _note = TextEditingController(text: r?.note ?? e?.note ?? '');
  }

  @override
  void dispose() {
    _note.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    _noteFocus.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = DateTime(
            picked.year,
            picked.month,
            picked.day,
            _date.hour,
            _date.minute,
          ));
    }
  }

  void _save() {
    final amount = _expr.isEmpty ? 0.0 : evaluateExpression(_expr);
    if (amount == null || !amount.isFinite) {
      setState(() => _error = 'Invalid amount');
      return;
    }
    if ((amount * 10000).round() < 0) {
      setState(() => _error = _negativeError);
      return;
    }
    final value = double.parse(amount.toStringAsFixed(4)) + 0.0;
    final store = StoreScope.of(context);
    if (_isRule) {
      final r = widget.rule;
      final current = monthKey(DateTime.now());
      store.upsertRecurring(Recurring(
        id: r?.id ?? newTxnId(),
        type: _type,
        amount: value,
        category: _category,
        note: _note.text.trim(),
        day: _day,
        startMonth: r?.startMonth ?? current,
        lastMonth: r?.lastMonth ?? current - 1,
      ));
    } else {
      store.upsert(Txn(
        id: widget.existing?.id ?? newTxnId(),
        type: _type,
        amount: value,
        category: _category,
        note: _note.text.trim().isEmpty ? _category : _note.text.trim(),
        date: _date,
        recurringId: widget.existing?.recurringId,
      ));
    }
    Navigator.of(context).pop(true);
  }

  List<String> _labels(List<Txn> txns) {
    final counts = <String, int>{};
    final last = <String, Txn>{};
    for (final t in txns) {
      final n = t.note.trim();
      if (n.isEmpty || n == t.category || t.type != _type || t.category != _category) continue;
      counts[n] = (counts[n] ?? 0) + 1;
      final prev = last[n];
      if (prev == null || t.date.isAfter(prev.date)) last[n] = t;
    }
    final typed = _expr.isEmpty ? null : evaluateExpression(_expr);
    bool matches(String n) =>
        typed != null && typed.isFinite && (last[n]!.amount * 10000).round() == (typed * 10000).round();
    final keys = counts.keys.toList()
      ..sort((a, b) {
        final ma = matches(a), mb = matches(b);
        if (ma != mb) return ma ? -1 : 1;
        if (ma) return last[b]!.date.compareTo(last[a]!.date);
        return counts[b]!.compareTo(counts[a]!);
      });
    return keys.take(8).toList();
  }

  void _selectCategory(TxnType type, String category) {
    if (type == _type && category == _category) return;
    setState(() {
      _type = type;
      _category = category;
      _expr = '';
      _error = null;
      _note.clear();
    });
  }

  void _applyLabel(String label) {
    Txn? last;
    for (final t in StoreScope.of(context).txns) {
      if (t.type != _type || t.category != _category || t.note.trim() != label) continue;
      if (last == null || t.date.isAfter(last.date)) last = t;
    }
    setState(() {
      _note.text = label;
      _note.selection = TextSelection.collapsed(offset: label.length);
      if (last != null && (_expr.isEmpty || _autofilled)) {
        _expr = amountText(last.amount);
        _autofilled = true;
        _error = null;
      }
    });
  }

  Widget _header(Category cat, ColorScheme scheme, TextTheme text) {
    final preview = hasOperator(_expr) ? evaluateExpression(_expr) : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
      child: IntrinsicHeight(
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: Colors.transparent,
              child: Icon(cat.icon, color: scheme.onSurface, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '\$${_expr.isEmpty ? '0' : _expr}',
                      style: text.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: _expr.isEmpty
                            ? scheme.outline
                            : (_type == TxnType.income ? incomeColor(context) : expenseColor(context))
                                .withValues(alpha: _autofilled ? 0.5 : 1),
                      ),
                    ),
                  ),
                  if (_error != null)
                    Text(_error!, style: text.bodySmall?.copyWith(color: scheme.error))
                  else if (_expr.isNotEmpty && ((evaluateExpression(_expr) ?? 0) * 10000).round() < 0)
                    Text(_negativeError, style: text.bodySmall?.copyWith(color: scheme.error))
                  else if (preview != null)
                    Text('= ${formatMoney(preview)}',
                        style: text.bodySmall?.copyWith(color: scheme.outline)),
                ],
              ),
            ),
            VerticalDivider(width: 24, color: scheme.outlineVariant),
            Expanded(
              child: TextField(
                controller: _note,
                focusNode: _noteFocus,
                decoration: const InputDecoration(
                  hintText: 'Add a note',
                  border: InputBorder.none,
                  isDense: true,
                ),
                onSubmitted: (_) => _noteFocus.unfocus(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateBar(ColorScheme scheme, TextTheme text) {
    final now = DateTime.now();
    final isToday = _date.year == now.year && _date.month == now.month && _date.day == now.day;
    void shift(int days) => setState(() => _date = _date.add(Duration(days: days)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
      child: Material(
        color: scheme.surfaceContainerHighest,
        shape: const StadiumBorder(),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => shift(-1),
            ),
            Expanded(
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: _pickDate,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.calendar_today, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        '${isToday ? 'Today  ' : ''}${formatDate(_date)}, ${_date.year}',
                        style: text.titleSmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => shift(1),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDay() async {
    _noteFocus.unfocus();
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Day of month'),
        content: SizedBox(
          width: 320,
          child: GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              for (var d = 1; d <= 31; d++)
                d == _day
                    ? IconButton.filled(
                        onPressed: () => Navigator.pop(ctx, d),
                        icon: Text('$d'),
                      )
                    : IconButton(
                        onPressed: () => Navigator.pop(ctx, d),
                        icon: Text('$d'),
                      ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) setState(() => _day = picked);
  }

  Widget _dayBar(ColorScheme scheme, TextTheme text) {
    void shift(int d) => setState(() => _day = (_day - 1 + d) % 31 + 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
      child: Material(
        color: scheme.surfaceContainerHighest,
        shape: const StadiumBorder(),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => shift(-1),
            ),
            Expanded(
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: _pickDay,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.repeat, size: 18),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Every month on day $_day${_day > 28 ? ' or last day' : ''}',
                          style: text.titleSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => shift(1),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null || widget.rule != null;
    final scheme = Theme.of(context).colorScheme;
    final cats = categoriesFor(_type);
    final labels = _labels(StoreScope.of(context).txns);
    final text = Theme.of(context).textTheme;
    final cat = cats.firstWhere((c) => c.name == _category, orElse: () => cats.first);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(_isRule
            ? (isEdit ? 'Edit Recurring' : 'New Recurring')
            : (isEdit ? 'Edit Record' : 'New Record')),
        actions: [
          if (isEdit)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (widget.rule != null) {
                  if (!await confirmDeleteRecurring(context, widget.rule!)) return;
                } else {
                  StoreScope.of(context).delete(widget.existing!.id);
                }
                if (context.mounted) Navigator.of(context).pop(true);
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<TxnType>(
                  segments: const [
                    ButtonSegment(value: TxnType.expense, label: Text('Expense'), icon: Icon(Icons.remove)),
                    ButtonSegment(value: TxnType.income, label: Text('Income'), icon: Icon(Icons.add)),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => _selectCategory(s.first, categoriesFor(s.first).first.name),
                ),
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.1,
                  children: [
                    for (final c in cats)
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _selectCategory(_type, c.name),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Icon(
                                c.icon,
                                color: _category == c.name ? scheme.primary : scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _category == c.name ? scheme.primary : null,
                                fontWeight: _category == c.name ? FontWeight.bold : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Material(
            color: scheme.surfaceContainer,
            child: SafeArea(
              top: false,
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _header(cat, scheme, text),
                  if (labels.isNotEmpty)
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final l in labels)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ActionChip(
                                label: Text(l),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _applyLabel(l),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: MediaQuery.viewInsetsOf(context).bottom),
                    child: Padding(
                      padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _isRule ? _dayBar(scheme, text) : _dateBar(scheme, text),
                          CalculatorKeypad(
                            expression: _expr,
                            provisional: _autofilled,
                            onChanged: (v) => setState(() {
                              _expr = v;
                              _autofilled = false;
                              _error = null;
                            }),
                            onSave: _save,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
