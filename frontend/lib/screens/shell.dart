import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/common.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'receive_screen.dart';
import 'scan_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appState.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) appState.refresh();
  }

  @override
  Widget build(BuildContext context) {
    const pages = [HomeScreen(), HistoryScreen(), ReceiveScreen(), ProfileScreen()];
    // Tabs: Home, History, (Scan opens a new screen), Receive, Profile
    final selected = _tab >= 2 ? _tab + 1 : _tab;

    return Scaffold(
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (i) async {
          if (i == 2) {
            await push(context, const ScanScreen());
            appState.refresh();
            return;
          }
          setState(() => _tab = i > 2 ? i - 1 : i);
          appState.refresh();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'History'),
          NavigationDestination(icon: Icon(Icons.qr_code_scanner, size: 32), label: 'Scan'),
          NavigationDestination(icon: Icon(Icons.qr_code_2), label: 'Receive'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
