import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api.dart';
import '../main.dart';

class ReceiveScreen extends StatefulWidget {
  const ReceiveScreen({super.key});

  @override
  State<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends State<ReceiveScreen> {
  final _amount = TextEditingController();
  String? _payload;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// Empty amount gives your permanent QR; otherwise a one-time request.
  Future<void> _generate() async {
    final text = _amount.text.trim();
    final amount = int.tryParse(text);
    if (text.isNotEmpty && (amount == null || amount < 1)) {
      showMessage(context, 'Enter a whole amount');
      return;
    }
    try {
      final payload = amount == null ? await Api.myQr() : await Api.requestQr(amount);
      if (mounted) setState(() => _payload = payload);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = _payload;

    return Scaffold(
      appBar: AppBar(title: const Text('Receive')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (payload != null) ...[
            Center(child: QrImageView(data: payload, size: 240, backgroundColor: Colors.white)),
            SelectableText(payload, textAlign: TextAlign.center),
          ],
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Request amount (optional)'),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _generate, child: const Text('Generate QR')),
        ],
      ),
    );
  }
}
