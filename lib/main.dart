import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'data/family_store.dart';
import 'firebase_config.dart';
import 'screens/account_gate.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (isFirebaseConfigured) {
    await Firebase.initializeApp(options: firebaseConfig);
    runApp(const FamilyExpensesApp(home: AccountGate()));
  } else {
    runApp(FamilyExpensesApp(home: HomeScreen(store: DemoStore())));
  }
}

class FamilyExpensesApp extends StatelessWidget {
  const FamilyExpensesApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Family Expenses',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: home,
  );
}
