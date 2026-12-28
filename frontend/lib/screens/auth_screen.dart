import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import 'home_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _username = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  bool _register = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_username, _name, _password, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      if (_register) {
        await Api.register(_username.text.trim(), _name.text.trim(), _password.text, _pin.text);
      } else {
        await Api.login(_username.text.trim(), _password.text);
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_register ? 'Create account' : 'QuickPay login')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(controller: _username, decoration: const InputDecoration(labelText: 'Username')),
          if (_register)
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name')),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          if (_register)
            TextField(
              controller: _pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'PIN (4-6 digits)'),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_register ? 'Register' : 'Log in'),
          ),
          TextButton(
            onPressed: () => setState(() => _register = !_register),
            child: Text(_register ? 'I already have an account' : 'Create a new account'),
          ),
        ],
      ),
    );
  }
}
