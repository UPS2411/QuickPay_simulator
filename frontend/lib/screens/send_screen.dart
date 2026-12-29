import 'package:flutter/material.dart';

import '../api.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import 'pay_screen.dart';

class SendScreen extends StatefulWidget {
  const SendScreen({super.key});

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  final _username = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final text = _username.text.trim().toLowerCase().replaceFirst('@', '');
    if (text.isEmpty || _busy) return;
    if (text == appState.me?.username) {
      showMessage(context, 'You cannot pay yourself');
      return;
    }
    setState(() => _busy = true);
    try {
      final user = await Api.lookup(text);
      if (!mounted) return;
      await push(context, PayScreen.username(username: user.username, name: user.name, image: user.image));
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = appState.me;
    return Scaffold(
      appBar: AppBar(title: const Text('Send money')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _username,
            autofocus: true,
            autocorrect: false,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _find(),
            decoration: InputDecoration(
              labelText: 'Username',
              prefixIcon: const Icon(Icons.alternate_email),
              suffixIcon: IconButton(onPressed: _busy ? null : _find, icon: const Icon(Icons.arrow_forward)),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          const SizedBox(height: 16),
          if (me != null)
            for (final tx in appState.recentPayees)
              ListTile(
                leading: Avatar(image: tx.otherImage(me.id), name: tx.otherName(me.id)),
                title: Text(tx.otherName(me.id)),
                subtitle: Text('@${tx.otherUsername(me.id)}'),
                onTap: () {
                  _username.text = tx.otherUsername(me.id);
                  _find();
                },
              ),
        ],
      ),
    );
  }
}
