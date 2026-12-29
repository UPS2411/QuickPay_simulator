import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'shell.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController(text: Api.lastUsername);
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  int _image = 1;
  bool _register = false;
  bool _busy = false;
  bool _hidden = true;

  @override
  void dispose() {
    for (final c in [_username, _name, _password, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final username = _username.text.trim().toLowerCase();
      if (_register) {
        await Api.register(username, _name.text.trim(), _password.text, _pin.text, _image);
      } else {
        await Api.login(username, _password.text);
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const Shell()));
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 24),
              Center(
                child: _register
                    ? Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          GestureDetector(
                            onTap: () async {
                              final picked = await pickAvatar(context, _image);
                              if (picked != null && mounted) setState(() => _image = picked);
                            },
                            child: Avatar(image: _image, size: 104),
                          ),
                          const IgnorePointer(child: CircleAvatar(radius: 16, child: Icon(Icons.edit, size: 16))),
                        ],
                      )
                    : Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(28)),
                        child: const Icon(Icons.bolt, color: Colors.white, size: 52),
                      ),
              ),
              const SizedBox(height: 20),
              Text(
                _register ? 'Create your account' : 'Welcome to QuickPay',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _username,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.alternate_email)),
                validator: (v) => RegExp(r'^[a-zA-Z0-9_.]{3,20}$').hasMatch(v?.trim() ?? '')
                    ? null
                    : '3-20 letters, numbers, _ or .',
              ),
              if (_register) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  maxLength: 50,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Full name', prefixIcon: Icon(Icons.person_outline), counterText: ''),
                  validator: (v) => (v?.trim().isEmpty ?? true) ? 'Enter your name' : null,
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: _hidden,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
                validator: (v) => (v?.length ?? 0) >= 4 ? null : 'At least 4 characters',
              ),
              if (_register) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _pin,
                  obscureText: true,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                      labelText: 'Payment PIN (4-6 digits)', prefixIcon: Icon(Icons.pin_outlined), counterText: ''),
                  validator: (v) => (v?.length ?? 0) >= 4 ? null : '4 to 6 digits',
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_register ? 'Create account' : 'Log in'),
              ),
              TextButton(
                onPressed: _busy ? null : () => setState(() => _register = !_register),
                child: Text(_register ? 'I already have an account' : 'New here? Create an account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
