import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_options.dart';
import 'screens/home_shell.dart';
import 'screens/sign_in_page.dart';
import 'store.dart';
import 'widgets/ignore_keyboard.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final store = AppStore();
  await store.load();
  runApp(MoneyTrackerApp(store: store));
}

class MoneyTrackerApp extends StatelessWidget {
  final AppStore store;
  const MoneyTrackerApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    const seed = Colors.lightBlue;
    return StoreScope(
      store: store,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'Money Tracker',
          debugShowCheckedModeBanner: false,
          themeMode: store.themeMode,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: seed),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: seed,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          home: !store.authReady
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : store.user == null
                  ? const SignInPage()
                  : const IgnoreKeyboard(child: HomeShell()),
        ),
      ),
    );
  }
}
