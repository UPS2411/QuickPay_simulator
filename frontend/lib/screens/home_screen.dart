import 'package:flutter/material.dart';

import '../api.dart';
import 'auth_screen.dart';
import 'history_screen.dart';
import 'pay_screen.dart';
import 'receive_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Api.me();
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 401) {
        await _logout();
      } else {
        setState(() => _error = e.message);
      }
    }
  }

  Future<void> _logout() async {
    await Api.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AuthScreen()));
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    await _load(); // balance may have changed
  }

  Widget _menu(IconData icon, String title, Widget screen) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(screen),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _data?['user'] as Map<String, dynamic>?;
    final card = _data?['card'] as Map<String, dynamic>?;

    return Scaffold(
      appBar: AppBar(
        title: const Text('QuickPay'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null) Text(_error!),
          if (user == null && _error == null) const Center(child: CircularProgressIndicator()),
          if (user != null) ...[
            Text('Hello, ${user['name']} (@${user['username']})'),
            Text('₹${user['balance']}', style: Theme.of(context).textTheme.displaySmall),
            Text('Card: ${card?['card_number'] ?? '-'}'),
            const SizedBox(height: 16),
            _menu(Icons.send, 'Pay', const PayScreen()),
            _menu(Icons.qr_code, 'Receive', const ReceiveScreen()),
            _menu(Icons.history, 'History', const HistoryScreen()),
          ],
        ],
      ),
    );
  }
}
