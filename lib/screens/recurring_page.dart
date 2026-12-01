import 'package:material_ui/material_ui.dart';

import '../models/txn.dart';
import '../store.dart';
import 'edit_txn_page.dart';
import 'records_page.dart' show signColor;

Future<bool> confirmDeleteRecurring(BuildContext context, Recurring rule) async {
  final store = StoreScope.of(context);
  final count = store.txns.where((t) => t.recurringId == rule.id).length;
  final choice = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete recurring item?'),
      content: Text(count == 0
          ? 'No records have been added by this item yet.'
          : 'It has added $count record${count == 1 ? '' : 's'}. Delete them too?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        if (count > 0)
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete records too'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(count > 0 ? 'Keep records' : 'Delete'),
        ),
      ],
    ),
  );
  if (choice == null) return false;
  store.deleteRecurring(rule.id, deleteRecords: choice);
  return true;
}

class RecurringPage extends StatelessWidget {
  const RecurringPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final rules = store.recurring;
    return Scaffold(
      appBar: AppBar(title: const Text('Recurring')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const EditTxnPage(recurring: true)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: rules.isEmpty
          ? Center(
              child: Text(
                'No recurring items',
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                for (final r in rules)
                  Builder(builder: (context) {
                    final cat = categoryOf(r.type, r.category);
                    final signed = r.type == TxnType.income ? r.amount : -r.amount;
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.transparent,
                        child: Icon(cat.icon, color: Theme.of(context).colorScheme.onSurface),
                      ),
                      title: Text(r.note.isEmpty ? cat.name : r.note),
                      subtitle: Text('Every month on day ${r.day}'),
                      trailing: Text(
                        formatMoney(r.amount),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: signColor(context, signed),
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => EditTxnPage(rule: r)),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
