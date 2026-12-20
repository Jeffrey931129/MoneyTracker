import 'package:material_ui/material_ui.dart';

import '../store.dart';
import '../updater.dart';
import '../widgets/carrier.dart';
import '../widgets/ignore_keyboard.dart';
import '../widgets/update_dialog.dart';
import 'recurring_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Settings', style: text.headlineSmall),
        const SizedBox(height: 24),
        Text('Theme', style: text.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
            ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
          ],
          selected: {store.themeMode},
          onSelectionChanged: (s) => store.setThemeMode(s.first),
        ),
        const SizedBox(height: 32),
        Text('Account', style: text.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: CircleAvatar(
              foregroundImage: store.avatar == null ? null : MemoryImage(store.avatar!),
              child: const Icon(Icons.person),
            ),
            title: Text(store.user?.displayName ?? 'Signed in'),
            subtitle: Text(store.user?.email ?? ''),
            trailing: TextButton(
              onPressed: () => store.signOut(),
              child: const Text('Sign out'),
            ),
          ),
        ),
        const SizedBox(height: 32),
        Text('Records', style: text.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.repeat),
            title: const Text('Recurring'),
            subtitle: Text(
              store.recurring.isEmpty ? 'None' : '${store.recurring.length} monthly items',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const IgnoreKeyboard(child: RecurringPage())),
            ),
          ),
        ),
        const SizedBox(height: 32),
        Text('Invoice', style: text.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.receipt_long),
            title: const Text('Mobile barcode'),
            subtitle: Text(store.carrier ?? 'Not set'),
            trailing: const Icon(Icons.edit),
            onTap: () => editCarrier(context),
          ),
        ),
        const SizedBox(height: 32),
        Text('Data', style: text.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
            title: Text('Clear all records', style: TextStyle(color: Theme.of(context).colorScheme.error)),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Clear all records?'),
                  content: const Text('This cannot be undone.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
                  ],
                ),
              );
              if (ok == true) store.clearAll();
            },
          ),
        ),
        const SizedBox(height: 32),
        Text('About', style: text.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.system_update),
            title: const Text('Check for updates'),
            subtitle: FutureBuilder<String>(
              future: currentAppVersion(),
              builder: (_, snap) => Text(snap.hasData ? 'v${snap.data}' : ''),
            ),
            onTap: () => checkForUpdateManually(context),
          ),
        ),
      ],
    );
  }
}
