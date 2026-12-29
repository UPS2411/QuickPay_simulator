import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../format.dart';
import '../widgets/common.dart';
import '../widgets/keypad.dart';
import 'result_screen.dart';

/// Merchant screen: you receive the money, the card owner enters their PIN.
class ChargeCardScreen extends StatefulWidget {
  const ChargeCardScreen({super.key, this.cardNumber});

  final String? cardNumber;

  @override
  State<ChargeCardScreen> createState() => _ChargeCardScreenState();
}

class _ChargeCardScreenState extends State<ChargeCardScreen> {
  late final _card = TextEditingController(text: widget.cardNumber);
  final _amount = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _card.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _charge() async {
    final number = _card.text.replaceAll(RegExp(r'\s'), '');
    final amount = int.tryParse(_amount.text);
    if (number.length != 16) return showMessage(context, 'Card number has 16 digits');
    if (amount == null || amount < 1 || amount > 1000000) {
      return showMessage(context, 'Enter an amount up to ${money(1000000)}');
    }
    setState(() => _busy = true);
    try {
      final pin = await askPin(context, title: 'Card owner: PIN for ${money(amount)}');
      if (pin == null || !mounted) return;
      await runPayment(
        context,
        amount: amount,
        to: 'Card ending ${number.substring(12)}',
        pay: () => Api.chargeCard(number, amount, pin),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Charge a card')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        TextField(
          controller: _card,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(16)],
          decoration: const InputDecoration(labelText: "Payer's card number", prefixIcon: Icon(Icons.credit_card)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Amount', prefixIcon: Icon(Icons.currency_rupee)),
        ),
        const SizedBox(height: 24),
        FilledButton(onPressed: _busy ? null : _charge, child: const Text('Charge')),
      ]),
    );
  }
}
