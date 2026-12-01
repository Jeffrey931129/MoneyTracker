import 'package:material_ui/material_ui.dart';

import '../models/txn.dart';
import '../parsers/quick_text_parser.dart';
import '../store.dart';
import 'records_page.dart';

class QuickTextPage extends StatefulWidget {
  const QuickTextPage({super.key});

  @override
  State<QuickTextPage> createState() => _QuickTextPageState();
}

class _QuickTextPageState extends State<QuickTextPage> {
  final _controller = TextEditingController();
  List<ParsedEntry> _entries = [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _parse(String value) {
    final now = DateTime.now();
    setState(() {
      _entries = value
          .split('\n')
          .where((l) => l.trim().isNotEmpty)
          .map((l) => parseQuickLine(l, now))
          .toList();
    });
  }

  void _saveAll() {
    final store = StoreScope.of(context);
    final valid = _entries.where((e) => e.txn != null).toList();
    if (valid.isEmpty) return;
    for (final e in valid) {
      final t = e.txn!;
      store.upsert(Txn(
        id: newTxnId(),
        type: t.type,
        amount: t.amount,
        category: t.category,
        note: t.note,
        date: t.date,
      ));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added ${valid.length} record${valid.length == 1 ? '' : 's'}')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final validCount = _entries.where((e) => e.txn != null).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Quick Text')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 8,
            onChanged: _parse,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'One record per line, e.g.\nlunch 120\nyesterday taxi 35\nsalary 45000',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tip: use the keyboard microphone for voice input. "yesterday" adjusts the date, a leading + means income.',
            style: text.bodySmall?.copyWith(color: scheme.outline),
          ),
          const SizedBox(height: 16),
          if (_entries.isNotEmpty) Text('Preview', style: text.titleSmall),
          for (final e in _entries)
            if (e.txn == null)
              ListTile(
                leading: Icon(Icons.error_outline, color: scheme.error),
                title: Text(e.source),
                subtitle: const Text('No amount found, will be skipped'),
              )
            else
              _PreviewTile(txn: e.txn!),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: validCount == 0 ? null : _saveAll,
            icon: const Icon(Icons.check),
            label: Text(validCount == 0 ? 'Save' : 'Save $validCount'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ),
      ),
    );
  }
}

class _PreviewTile extends StatelessWidget {
  final Txn txn;
  const _PreviewTile({required this.txn});

  @override
  Widget build(BuildContext context) {
    final cat = categoryOf(txn.type, txn.category);
    final isIncome = txn.type == TxnType.income;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: Colors.transparent,
        child: Icon(cat.icon, color: Theme.of(context).colorScheme.onSurface),
      ),
      title: Text('${cat.name}${txn.note.isEmpty ? '' : ' - ${txn.note}'}'),
      subtitle: Text(formatDate(txn.date)),
      trailing: Text(
        '${isIncome ? '+' : '-'}${formatMoney(txn.amount)}',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: isIncome ? incomeColor(context) : expenseColor(context),
            ),
      ),
    );
  }
}
