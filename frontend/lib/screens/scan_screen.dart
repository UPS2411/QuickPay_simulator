import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../api.dart';
import '../widgets/common.dart';
import 'charge_card_screen.dart';
import 'pay_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _handling = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handle(String? text) async {
    if (_handling || text == null) return;
    _handling = true;
    try {
      if (text.startsWith('quickpay://card?n=')) {
        final number = text.substring('quickpay://card?n='.length);
        await Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => ChargeCardScreen(cardNumber: number)));
        return;
      }
      if (!text.startsWith('quickpay://')) {
        throw ApiException(400, 'This is not a QuickPay QR code');
      }
      final (receiver, amount) = await Api.decodeQr(text);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => PayScreen.qr(receiver: receiver, payload: text, amount: amount)));
    } on ApiException catch (e) {
      if (!mounted) return;
      showMessage(context, e.message);
      // Pause so the same code is not reported over and over
      await Future<void>.delayed(const Duration(seconds: 2));
      _handling = false;
    }
  }

  Future<void> _fromGallery() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final capture = await _controller.analyzeImage(file.path);
      if (!mounted) return;
      final codes = capture?.barcodes ?? const <Barcode>[];
      if (codes.isEmpty) {
        showMessage(context, 'No QR code found in that picture');
        return;
      }
      await _handle(codes.first.rawValue);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not read that picture');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR'), actions: [
        IconButton(icon: const Icon(Icons.flash_on), onPressed: () => _controller.toggleTorch()),
        IconButton(icon: const Icon(Icons.cameraswitch), onPressed: () => _controller.switchCamera()),
      ]),
      body: Stack(children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            if (capture.barcodes.isNotEmpty) _handle(capture.barcodes.first.rawValue);
          },
          errorBuilder: (context, error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                error.errorCode == MobileScannerErrorCode.permissionDenied
                    ? 'Camera permission is off. Allow it in Settings, or pick a picture below.'
                    : 'Camera is not available. You can pick a picture below.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 32,
          child: SafeArea(
            child: FilledButton.icon(
              onPressed: _fromGallery,
              icon: const Icon(Icons.photo_library),
              label: const Text('Scan from gallery'),
            ),
          ),
        ),
      ]),
    );
  }
}
