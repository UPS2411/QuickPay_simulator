import 'package:flutter/material.dart';

import '../api.dart';
import '../app_state.dart';
import '../main.dart';
import '../widgets/common.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _save(BuildContext context, Future<void> Function() action, String done) async {
    try {
      await action();
      await appState.refresh();
      if (context.mounted) showMessage(context, done);
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  /// Small form dialog. Returns the typed values, or null if cancelled.
  Future<List<String>?> _ask(BuildContext context, String title, List<(String, bool)> fields) {
    final values = List.filled(fields.length, '');
    return showDialog<List<String>>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < fields.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  obscureText: fields[i].$2,
                  decoration: InputDecoration(labelText: fields[i].$1),
                  onChanged: (v) => values[i] = v,
                ),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialog, values), child: const Text('Save')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final me = appState.me;
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (me != null) ...[
              Center(child: Avatar(image: me.image, name: me.name, size: 120)),
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Change picture'),
                  onPressed: () async {
                    final picked = await pickAvatar(context, me.image);
                    if (picked == null || !context.mounted) return;
                    await _save(context, () => Api.updateProfile(image: picked), 'Picture updated');
                  },
                ),
              ),
              Center(child: Text('@${me.username}')),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: Text(me.name),
                subtitle: const Text('Change name'),
                onTap: () async {
                  final v = await _ask(context, 'Change name', [('New name', false)]);
                  if (v == null || v[0].trim().isEmpty || !context.mounted) return;
                  await _save(context, () => Api.updateProfile(name: v[0].trim()), 'Name updated');
                },
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Change password'),
                onTap: () async {
                  final v = await _ask(context, 'Change password', [('Current password', true), ('New password', true)]);
                  if (v == null || !context.mounted) return;
                  await _save(context, () => Api.changePassword(v[0], v[1]), 'Password changed');
                },
              ),
              ListTile(
                leading: const Icon(Icons.pin_outlined),
                title: const Text('Change payment PIN'),
                onTap: () async {
                  final v = await _ask(context, 'Change PIN', [('Password', true), ('New PIN (4-6 digits)', true)]);
                  if (v == null || !context.mounted) return;
                  await _save(context, () => Api.changePin(v[0], v[1]), 'PIN changed');
                },
              ),
            ],
            Padding(
              padding: const EdgeInsets.all(16),
              child: ValueListenableBuilder<ThemeMode>(
                valueListenable: themeMode,
                builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => saveTheme(s.first),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log out'),
              onTap: () async {
                await Api.logout();
                goToLogin();
              },
            ),
          ]);
        },
      ),
    );
  }
}
