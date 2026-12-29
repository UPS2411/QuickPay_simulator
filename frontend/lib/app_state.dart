import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

/// Data shared by the main tabs.
class AppState extends ChangeNotifier {
  static const pageSize = 50;

  User? me;
  String? cardNumber;
  List<Tx> transactions = [];
  bool hasMore = false;
  String? error;
  int _session = 0;

  /// Shows the saved profile at once, before the server replies.
  Future<void> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('user');
    if (saved == null) return;
    try {
      me = User.fromJson(jsonDecode(saved) as Map<String, dynamic>);
      cardNumber = prefs.getString('card');
    } catch (_) {
      await prefs.remove('user');
    }
  }

  Future<void> _save(User user, String? card) async {
    final prefs = await SharedPreferences.getInstance();
    final session = _session;
    await prefs.setString(
      'user',
      jsonEncode({
        'user_id': user.id,
        'username': user.username,
        'name': user.name,
        'profile_image': user.image,
        'balance': user.balance,
      }),
    );
    if (card != null) await prefs.setString('card', card);
    if (session != _session) await _forget(); // logged out while saving
  }

  Future<void> _forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user');
    await prefs.remove('card');
  }

  Future<void> refresh() async {
    final session = _session;
    try {
      final (user, card) = await Api.me();
      final list = await Api.transactions(limit: pageSize);
      if (session != _session) return; // logged out meanwhile
      me = user;
      cardNumber = card;
      transactions = list;
      hasMore = list.length == pageSize;
      error = null;
      await _save(user, card);
      if (session != _session) return;
    } on ApiException catch (e) {
      if (session != _session) return;
      error = e.message;
    }
    notifyListeners();
  }

  Future<void> loadMore() async {
    final session = _session;
    final more = await Api.transactions(limit: pageSize, offset: transactions.length);
    if (session != _session) return;
    final known = transactions.map((t) => t.id).toSet();
    transactions = [...transactions, ...more.where((t) => !known.contains(t.id))];
    hasMore = more.length == pageSize;
    notifyListeners();
  }

  void clear() {
    _session++;
    me = null;
    cardNumber = null;
    transactions = [];
    hasMore = false;
    error = null;
    _forget();
  }

  /// People you recently paid, newest first.
  List<Tx> get recentPayees {
    final user = me;
    if (user == null) return [];
    final seen = <String>{};
    return transactions
        .where((t) => t.success && t.sentBy(user.id) && t.method != 'CARD')
        .where((t) => seen.add(t.otherUsername(user.id)))
        .take(8)
        .toList();
  }
}

final appState = AppState();
final themeMode = ValueNotifier(ThemeMode.system);

Future<void> loadTheme() async {
  final prefs = await SharedPreferences.getInstance();
  themeMode.value = ThemeMode.values[prefs.getInt('theme') ?? 0];
}

Future<void> saveTheme(ThemeMode mode) async {
  themeMode.value = mode;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt('theme', mode.index);
}
