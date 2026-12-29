import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../format.dart';
import '../models.dart';
import '../screens/transaction_screen.dart';
import '../theme.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

/// App logo. Tries icon.jpeg, then icon.png, so either file name works.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .3),
      child: Image.asset(
        logoAsset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Image.asset(
          'assets/icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Icon(Icons.account_balance_wallet, size: size),
        ),
      ),
    );
  }
}

/// Profile picture from assets. Falls back to an initial if missing.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.image, this.name = '', this.size = 48});

  final int? image;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Container(
      color: scheme.primaryContainer,
      alignment: Alignment.center,
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: TextStyle(fontSize: size * .4, color: scheme.onPrimaryContainer),
      ),
    );
    final id = image;
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: id == null
            ? fallback
            : Image.asset(avatarAsset(id), fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

/// Bottom sheet with all profile pictures. Returns the chosen number.
Future<int?> pickAvatar(BuildContext context, int current) {
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SizedBox(
      height: MediaQuery.sizeOf(sheet).height * .65,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 90,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: avatarCount,
        itemBuilder: (context, index) {
          final id = index + 1;
          return InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.pop(context, id),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 3,
                  color: id == current ? Theme.of(context).colorScheme.primary : Colors.transparent,
                ),
              ),
              padding: const EdgeInsets.all(3),
              child: LayoutBuilder(
                builder: (_, box) => Avatar(image: id, name: '$id', size: box.maxWidth),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class TxTile extends StatelessWidget {
  const TxTile({super.key, required this.tx, required this.myId});

  final Tx tx;
  final int myId;

  @override
  Widget build(BuildContext context) {
    final sent = tx.sentBy(myId);
    return ListTile(
      leading: Avatar(image: tx.otherImage(myId), name: tx.otherName(myId)),
      title: Text(tx.otherName(myId), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${sent ? 'Sent' : 'Received'} • ${tx.methodLabel} • ${timeLabel(tx.time)}'),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${sent ? '-' : '+'}${money(tx.amount)}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: !tx.success ? bad : (sent ? null : good),
              decoration: tx.success ? null : TextDecoration.lineThrough,
            ),
          ),
          if (!tx.success) const Text('Failed', style: TextStyle(color: bad, fontSize: 12)),
        ],
      ),
      onTap: () => push(context, TransactionScreen(tx: tx, myId: myId)),
    );
  }
}

/// Shares the widget inside a RepaintBoundary with [key] as a PNG.
Future<void> shareAsImage(BuildContext context, GlobalKey key, String fileName, String text) async {
  try {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes!.buffer.asUint8List(), mimeType: 'image/png')],
      fileNameOverrides: [fileName],
      text: text,
    ));
  } catch (_) {
    if (context.mounted) showMessage(context, 'Could not share');
  }
}
