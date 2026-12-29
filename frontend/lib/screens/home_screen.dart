import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'card_screen.dart';
import 'charge_card_screen.dart';
import 'pay_screen.dart';
import 'scan_screen.dart';
import 'send_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showBalance = false;

  Future<void> _open(Widget screen) async {
    await push(context, screen);
    await appState.refresh();
  }

  Widget _action(IconData icon, String label, Widget screen) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(screen),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: scheme.primaryContainer,
                child: Icon(icon, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(height: 8),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final me = appState.me;
          if (me == null) {
            final error = appState.error;
            return Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(error),
                      TextButton(onPressed: appState.refresh, child: const Text('Try again')),
                    ]),
            );
          }
          final payees = appState.recentPayees;
          return RefreshIndicator(
            onRefresh: appState.refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: [
                  Avatar(image: me.image, name: me.name, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Hello,', style: Theme.of(context).textTheme.bodySmall),
                      Text(me.name,
                          style: Theme.of(context).textTheme.titleLarge, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ]),
                if (appState.error != null)
                  Text('Not up to date: ${appState.error}', style: const TextStyle(color: bad)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(24)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Available balance', style: TextStyle(color: Colors.white70)),
                    Row(children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _showBalance ? money(me.balance) : '₹ • • • • •',
                            style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      IconButton(
                        color: Colors.white,
                        icon: Icon(_showBalance ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _showBalance = !_showBalance),
                      ),
                    ]),
                    Text('@${me.username}', style: const TextStyle(color: Colors.white)),
                  ]),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  _action(Icons.send, 'Send', const SendScreen()),
                  _action(Icons.qr_code_scanner, 'Scan & pay', const ScanScreen()),
                  _action(Icons.credit_card, 'My card', const CardScreen()),
                  _action(Icons.point_of_sale, 'Charge card', const ChargeCardScreen()),
                ]),
                if (payees.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Pay again', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 90,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final tx in payees)
                          InkWell(
                            onTap: () => _open(PayScreen.username(
                              username: tx.otherUsername(me.id),
                              name: tx.otherName(me.id),
                              image: tx.otherImage(me.id),
                            )),
                            child: SizedBox(
                              width: 76,
                              child: Column(children: [
                                Avatar(image: tx.otherImage(me.id), name: tx.otherName(me.id), size: 56),
                                const SizedBox(height: 4),
                                Text(tx.otherName(me.id), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ]),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text('Recent activity', style: Theme.of(context).textTheme.titleMedium),
                if (appState.transactions.isEmpty)
                  const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No transactions yet'))),
                for (final tx in appState.transactions.take(5)) TxTile(tx: tx, myId: me.id),
              ],
            ),
          );
        },
      ),
    );
  }
}
