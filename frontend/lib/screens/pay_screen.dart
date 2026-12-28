import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';

enum PayMode { username, qr, card }

class PayScreen extends StatefulWidget {
  const PayScreen({super.key});

  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  final _target = TextEditingController();
  final _amount = TextEditingController();
  final _pin = TextEditingController();
  PayMode _mode = PayMode.username;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_target, _amount, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pay() async {
    final target = _target.text.trim();
    final pin = _pin.text;
    final amount = int.tryParse(_amount.text);
    // A payment request QR already contains its amount
    final isRequest = _mode == PayMode.qr && target.startsWith('quickpay://request');

    if (!isRequest && (amount == null || amount < 1)) {
      showMessage(context, 'Enter a whole amount');
      return;
    }

    setState(() => _busy = true);
    try {
      if (isRequest) {
        final info = await Api.decodeQr(target);
        if (!mounted) return;
        final receiver = info['receiver'] as Map<String, dynamic>;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text('Pay ₹${info['amount']} to @${receiver['username']}?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Pay')),
            ],
          ),
        );
        if (confirmed != true) return;
        await Api.payRequest(target, pin);
      } else {
        switch (_mode) {
          case PayMode.username:
            await Api.payUsername(target, amount!, pin);
          case PayMode.qr:
            await Api.payQr(target, amount!, pin);
          case PayMode.card:
            await Api.chargeCard(target, amount!, pin);
        }
      }
      if (!mounted) return;
      showMessage(context, 'Payment successful');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = switch (_mode) {
      PayMode.username => 'Receiver username',
      PayMode.qr => 'QR text (paste it here)',
      PayMode.card => "Payer's card number",
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Pay')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SegmentedButton<PayMode>(
            segments: const [
              ButtonSegment(value: PayMode.username, label: Text('Username')),
              ButtonSegment(value: PayMode.qr, label: Text('QR')),
              ButtonSegment(value: PayMode.card, label: Text('Charge card')),
            ],
            selected: {_mode},
            onSelectionChanged: (selected) => setState(() {
              _mode = selected.first;
              _target.clear();
              _pin.clear();
            }),
          ),
          TextField(controller: _target, decoration: InputDecoration(labelText: label)),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Amount',
              helperText: 'Ignored for payment request QR codes',
            ),
          ),
          TextField(
            controller: _pin,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: _mode == PayMode.card ? "Card owner's PIN" : 'Your PIN'),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _busy ? null : _pay, child: const Text('Confirm')),
        ],
      ),
    );
  }
}
