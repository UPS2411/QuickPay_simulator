import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CardScreen extends StatefulWidget {
  const CardScreen({super.key});

  @override
  State<CardScreen> createState() => _CardScreenState();
}

class _CardScreenState extends State<CardScreen> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final number = appState.cardNumber;
    final me = appState.me;
    return Scaffold(
      appBar: AppBar(title: const Text('My card')),
      body: number == null || me == null
          ? const Center(child: Text('No card found'))
          : ListView(padding: const EdgeInsets.all(20), children: [
              AspectRatio(
                aspectRatio: 1.586,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(20)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Row(children: [
                      Text('QuickPay',
                          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                      Spacer(),
                      Text('SIMULATOR', style: TextStyle(color: Colors.white70)),
                    ]),
                    const Spacer(),
                    FittedBox(
                      child: Text(
                        _show ? groupCard(number) : '••••  ••••  ••••  ${number.substring(number.length - 4)}',
                        style: const TextStyle(color: Colors.white, fontSize: 24, letterSpacing: 2),
                      ),
                    ),
                    const Spacer(),
                    Text(me.name.toUpperCase(), style: const TextStyle(color: Colors.white)),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _show = !_show),
                    icon: Icon(_show ? Icons.visibility_off : Icons.visibility),
                    label: Text(_show ? 'Hide' : 'Show'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: number));
                      if (context.mounted) showMessage(context, 'Card number copied');
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy'),
                  ),
                ),
              ]),
              const SizedBox(height: 24),
              const Text('Show this code to a merchant to pay by card', textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Center(
                child: QrImageView(data: 'quickpay://card?n=$number', size: 200, backgroundColor: Colors.white),
              ),
            ]),
    );
  }
}
