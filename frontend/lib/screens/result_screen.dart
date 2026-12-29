import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum PayOutcome { success, failed, unknown }

/// Sends the payment and shows the outcome. Wrong PIN and similar errors
/// keep the user on the current screen.
Future<void> runPayment(
  BuildContext context, {
  required int amount,
  required String to,
  required Future<Tx> Function() pay,
}) async {
  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())),
  );

  PayOutcome outcome;
  var detail = '';
  try {
    final tx = await pay();
    outcome = tx.success ? PayOutcome.success : PayOutcome.failed;
  } on ApiException catch (e) {
    detail = e.message;
    if (e.status == 402) {
      outcome = PayOutcome.failed;
    } else if (e.unknownOutcome) {
      outcome = PayOutcome.unknown;
    } else {
      // 401 already sends the user to the login screen
      if (e.status != 401 && context.mounted) {
        navigator.pop();
        showMessage(context, e.message);
      }
      return;
    }
  } catch (_) {
    outcome = PayOutcome.unknown;
  }

  appState.refresh(); // update balance and history
  if (!context.mounted) return;
  navigator.pop(); // loading dialog
  HapticFeedback.mediumImpact();
  navigator.pushReplacement(MaterialPageRoute(
    builder: (_) => ResultScreen(outcome: outcome, amount: amount, to: to, detail: detail),
  ));
}

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.outcome, required this.amount, required this.to, this.detail = ''});

  final PayOutcome outcome;
  final int amount;
  final String to;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final (icon, color, title) = switch (outcome) {
      PayOutcome.success => (Icons.check_circle, good, 'Payment successful'),
      PayOutcome.failed => (Icons.cancel, bad, 'Payment failed'),
      PayOutcome.unknown => (Icons.help, Colors.orange, 'Status unknown'),
    };
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
              child: Icon(icon, color: color, size: 120),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            Text(money(amount), style: Theme.of(context).textTheme.displaySmall),
            Text(to),
            const SizedBox(height: 12),
            Text(
              outcome == PayOutcome.unknown
                  ? 'The payment may have gone through. Check History before trying again.'
                  : detail,
              textAlign: TextAlign.center,
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Done'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
