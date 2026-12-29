import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Keypad extends StatelessWidget {
  const Keypad({super.key, required this.onDigit, required this.onDelete});

  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '<'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      childAspectRatio: 2,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final key in keys)
          if (key.isEmpty)
            const SizedBox()
          else
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                HapticFeedback.selectionClick();
                key == '<' ? onDelete() : onDigit(key);
              },
              child: Center(
                child: key == '<'
                    ? const Icon(Icons.backspace_outlined)
                    : Text(key, style: Theme.of(context).textTheme.headlineSmall),
              ),
            ),
      ],
    );
  }
}

/// Returns the entered PIN, or null if dismissed.
Future<String?> askPin(BuildContext context, {String title = 'Enter your PIN'}) {
  var pin = '';
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => StatefulBuilder(
      builder: (context, setSheet) {
        final primary = Theme.of(context).colorScheme.primary;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 6; i++)
                      Container(
                        margin: const EdgeInsets.all(6),
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < pin.length ? primary : Colors.transparent,
                          border: Border.all(color: primary),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Keypad(
                  onDigit: (d) => setSheet(() {
                    if (pin.length < 6) pin += d;
                  }),
                  onDelete: () => setSheet(() {
                    if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1);
                  }),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: pin.length >= 4 ? () => Navigator.pop(sheet, pin) : null,
                    child: const Text('Confirm'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
