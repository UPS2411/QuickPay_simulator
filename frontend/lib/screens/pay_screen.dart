import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../models.dart';
import '../widgets/common.dart';
import '../widgets/keypad.dart';
import 'result_screen.dart';

/// Amount + PIN screen for username, QR and payment request payments.
class PayScreen extends StatefulWidget {
  const PayScreen._({
    required this.username,
    required this.name,
    required this.image,
    this.payload,
    this.fixedAmount,
  });

  const PayScreen.username({required String username, required String name, int? image})
      : this._(username: username, name: name, image: image);

  PayScreen.qr({required User receiver, required String payload, int? amount})
      : this._(
          username: receiver.username,
          name: receiver.name,
          image: receiver.image,
          payload: payload,
          fixedAmount: amount,
        );

  final String username;
  final String name;
  final int? image;
  final String? payload;
  final int? fixedAmount;

  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  static const _max = 1000000;
  late int _amount = widget.fixedAmount ?? 0;
  bool _busy = false;

  Future<void> _pay() async {
    setState(() => _busy = true); // blocks double taps
    try {
      final pin = await askPin(context);
      if (pin == null || !mounted) return;
      final payload = widget.payload;
      await runPayment(
        context,
        amount: _amount,
        to: widget.name,
        pay: () {
          if (payload == null) return Api.payUsername(widget.username, _amount, pin);
          if (widget.fixedAmount != null) return Api.payRequest(payload, pin);
          return Api.payQr(payload, _amount, pin);
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fixed = widget.fixedAmount != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Pay')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Avatar(image: widget.image, name: widget.name, size: 72),
                const SizedBox(height: 8),
                Text(widget.name, style: Theme.of(context).textTheme.titleLarge),
                Text('@${widget.username}'),
                const SizedBox(height: 16),
                Text(money(_amount), style: Theme.of(context).textTheme.displayMedium),
                if (fixed) const Text('Amount set by the receiver'),
              ]),
            ),
          ),
          if (!fixed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Keypad(
                onDigit: (d) => setState(() {
                  final next = _amount * 10 + int.parse(d);
                  if (next <= _max) _amount = next;
                }),
                onDelete: () => setState(() => _amount ~/= 10),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy || _amount < 1 ? null : _pay,
                child: Text(_busy ? 'Please wait…' : 'Pay ${money(_amount)}'),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
