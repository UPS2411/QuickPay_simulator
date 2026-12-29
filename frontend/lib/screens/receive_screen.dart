import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api.dart';
import '../app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ReceiveScreen extends StatefulWidget {
  const ReceiveScreen({super.key});

  @override
  State<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends State<ReceiveScreen> {
  static const _validFor = Duration(minutes: 15);
  final _shareKey = GlobalKey();
  String? _payload;
  String? _error;
  int? _amount; // null = permanent QR
  DateTime? _expires;
  Timer? _timer;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _showPermanent();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _showPermanent() async {
    _timer?.cancel();
    setState(() {
      _payload = null;
      _amount = null;
      _expires = null;
      _error = null;
    });
    try {
      final payload = await Api.myQr();
      if (mounted && _amount == null) setState(() => _payload = payload);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _request() async {
    var text = '';
    final amount = await showDialog<int>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Request amount'),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
          decoration: const InputDecoration(prefixText: '₹ '),
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialog, int.tryParse(text)), child: const Text('Create QR')),
        ],
      ),
    );
    if (amount == null || !mounted) return;
    try {
      // Note the newest transaction so only later payments count
      final before = await Api.transactions(limit: 1);
      final lastId = before.isEmpty ? 0 : before.first.id;
      final payload = await Api.requestQr(amount);
      if (!mounted) return;
      _timer?.cancel();
      setState(() {
        _payload = payload;
        _amount = amount;
        _expires = DateTime.now().add(_validFor);
        _seconds = 0;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick(amount, lastId));
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _tick(int amount, int lastId) async {
    final expires = _expires;
    if (!mounted || expires == null) return;
    if (DateTime.now().isAfter(expires)) {
      showMessage(context, 'Payment request expired');
      _showPermanent();
      return;
    }
    setState(() => _seconds++);
    if (_seconds % 4 != 0) return;
    final timer = _timer;
    try {
      final list = await Api.transactions(limit: 10);
      final me = appState.me;
      if (!mounted || me == null || timer != _timer || !(timer?.isActive ?? false)) return;
      // Matched on amount and method: the API does not link a payment to one QR
      final paid = list.where((t) =>
          t.id > lastId && t.success && !t.sentBy(me.id) && t.method == 'QR_REQUEST' && t.amount == amount);
      if (paid.isEmpty) return;
      timer!.cancel();
      HapticFeedback.heavyImpact();
      appState.refresh();
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: good, size: 64),
          title: Text('Received ${money(amount)}'),
          content: Text('From ${paid.first.senderName ?? 'payer'}', textAlign: TextAlign.center),
          actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('OK'))],
        ),
      );
      if (mounted) _showPermanent();
    } on ApiException {
      // try again on the next tick
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = _payload;
    final amount = _amount;
    final expires = _expires;
    final me = appState.me;
    final left = expires?.difference(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Receive money')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (payload == null)
            SizedBox(
              height: 300,
              child: Center(child: _error == null ? const CircularProgressIndicator() : Text(_error!)),
            )
          else
            Center(
              child: RepaintBoundary(
                key: _shareKey,
                child: Container(
                  width: 300,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                  child: Column(children: [
                    if (me != null) ...[
                      Avatar(image: me.image, name: me.name, size: 56),
                      const SizedBox(height: 8),
                      Text(me.name,
                          style: const TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('@${me.username}', style: const TextStyle(color: Colors.black54)),
                    ],
                    QrImageView(data: payload, size: 220, backgroundColor: Colors.white),
                    Text(
                      amount == null ? 'Scan to pay with QuickPay' : 'Pay ${money(amount)}',
                      style: const TextStyle(color: Colors.black),
                    ),
                  ]),
                ),
              ),
            ),
          if (left != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Expires in ${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}',
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: payload == null
                ? null
                : () => shareAsImage(context, _shareKey, 'quickpay-qr.png', 'Pay me on QuickPay'),
            icon: const Icon(Icons.share),
            label: const Text('Share QR'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: amount == null ? _request : _showPermanent,
            icon: Icon(amount == null ? Icons.request_quote : Icons.qr_code_2),
            label: Text(amount == null ? 'Request an amount' : 'Back to my QR'),
          ),
        ],
      ),
    );
  }
}
