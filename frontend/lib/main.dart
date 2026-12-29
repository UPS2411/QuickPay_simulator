import 'package:flutter/material.dart';

import 'api.dart';
import 'app_state.dart';
import 'screens/auth_screen.dart';
import 'screens/shell.dart';
import 'theme.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([Api.loadToken(), loadTheme()]);
  if (Api.loggedIn) await appState.loadSaved();
  Api.onSessionExpired = goToLogin;
  runApp(const MyApp());
}

void goToLogin() {
  appState.clear();
  navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const AuthScreen()),
    (_) => false,
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (context, mode, _) => MaterialApp(
        title: 'QuickPay',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        home: Api.loggedIn ? const Shell() : const AuthScreen(),
      ),
    );
  }
}
