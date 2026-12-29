import 'package:flutter/material.dart';

import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'pay_screen.dart';

class TransactionScreen extends StatelessWidget {
  TransactionScreen({super.key, required this.tx, required this.myId});

  final Tx tx;
  final int myId;
  final _shareKey = GlobalKey();

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label),
          const SizedBox(width: 16),
          Expanded(
            child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final sent = tx.sentBy(myId);
    return Scaffold(
      appBar: AppBar(title: const Text('Receipt')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        RepaintBoundary(
          key: _shareKey,
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Avatar(image: tx.otherImage(myId), name: tx.otherName(myId), size: 72),
                const SizedBox(height: 8),
                Text(tx.otherName(myId), style: Theme.of(context).textTheme.titleLarge),
                Text(money(tx.amount), style: Theme.of(context).textTheme.displaySmall),
                Text(
                  tx.success ? (sent ? 'Paid successfully' : 'Received successfully') : 'Payment failed',
                  style: TextStyle(color: tx.success ? good : bad),
                ),
                const Divider(height: 32),
                _row('Transaction ID', '#${tx.id}'),
                _row('From', '@${tx.senderUsername ?? '-'}'),
                _row('To', '@${tx.receiverUsername ?? '-'}'),
                _row('Method', tx.methodLabel),
                _row('Date', '${dayLabel(tx.time)}, ${timeLabel(tx.time)}'),
                const SizedBox(height: 8),
                const Text('QuickPay simulator • no real money', style: TextStyle(fontSize: 11)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => shareAsImage(context, _shareKey, 'quickpay-receipt-${tx.id}.png', 'QuickPay receipt'),
          icon: const Icon(Icons.share),
          label: const Text('Share receipt'),
        ),
        if (sent && tx.method != 'CARD') ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => push(
              context,
              PayScreen.username(
                username: tx.otherUsername(myId),
                name: tx.otherName(myId),
                image: tx.otherImage(myId),
              ),
            ),
            child: const Text('Pay again'),
          ),
        ],
      ]),
    );
  }
}
