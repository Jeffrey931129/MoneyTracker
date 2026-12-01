import 'package:material_ui/material_ui.dart';

import '../models/txn.dart';
import '../store.dart';
import 'edit_txn_page.dart';
import 'records_page.dart';

class _Template {
  final Txn sample;
  int count;
  _Template(this.sample, this.count);
}

class HistoryPickPage extends StatefulWidget {
  const HistoryPickPage({super.key});

  @override
  State<HistoryPickPage> createState() => _HistoryPickPageState();
}

class _HistoryPickPageState extends State<HistoryPickPage> {
  String _query = '';

  List<_Template> _templates(List<Txn> txns) {
    final map = <String, _Template>{};
    for (final t in txns) {
      final key = '${t.type.name}|${t.category}|${t.note}|${t.amount}';
      final existing = map[key];
      if (existing == null) {
        map[key] = _Template(t, 1);
      } else {
        existing.count++;
      }
    }
    final list = map.values.toList()
      ..sort((a, b) {
        final c = b.count.compareTo(a.count);
        return c != 0 ? c : b.sample.date.compareTo(a.sample.date);
      });
    return list;
  }

  Txn _asToday(Txn t) => Txn(
        id: '',
        type: t.type,
        amount: t.amount,
        category: t.category,
        note: t.note,
        date: DateTime.now(),
      );

  void _quickAdd(Txn t) {
    final store = StoreScope.of(context);
    final txn = _asToday(t);
    final saved = Txn(
      id: newTxnId(),
      type: txn.type,
      amount: txn.amount,
      category: txn.category,
      note: txn.note,
      date: txn.date,
    );
    store.upsert(saved);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Added ${t.category} ${formatMoney(t.amount)}'),
        persist: false,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(label: 'Undo', onPressed: () => store.delete(saved.id)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final q = _query.trim().toLowerCase();
    final templates = _templates(store.txns)
        .where((t) =>
            q.isEmpty ||
            t.sample.note.toLowerCase().contains(q) ||
            t.sample.category.toLowerCase().contains(q))
        .take(50)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchBar(
              hintText: 'Search note or category',
              leading: const Icon(Icons.search),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Tap to edit before saving, or tap the bolt icon to add it for today instantly',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
          ),
          Expanded(
            child: templates.isEmpty
                ? Center(
                    child: Text(
                      store.txns.isEmpty ? 'No records yet' : 'No matching records',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline),
                    ),
                  )
                : ListView.builder(
                    itemCount: templates.length,
                    itemBuilder: (context, i) {
                      final tpl = templates[i];
                      final t = tpl.sample;
                      final cat = categoryOf(t.type, t.category);
                      final isIncome = t.type == TxnType.income;
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.transparent,
                          child: Icon(cat.icon, color: Theme.of(context).colorScheme.onSurface),
                        ),
                        title: Text(t.note.isEmpty ? cat.name : t.note),
                        subtitle: Text('${cat.name} - used ${tpl.count}x'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${isIncome ? '+' : '-'}${formatMoney(t.amount)}',
                              style: TextStyle(
                                color: isIncome ? incomeColor(context) : expenseColor(context),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Add for today',
                              icon: const Icon(Icons.bolt),
                              onPressed: () => _quickAdd(t),
                            ),
                          ],
                        ),
                        onTap: () async {
                          final saved = await Navigator.of(context).push<bool>(
                            MaterialPageRoute(builder: (_) => EditTxnPage(draft: _asToday(t))),
                          );
                          if (saved == true && context.mounted) Navigator.of(context).pop();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
