import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(this.status, this.message);

  final int status;
  final String message;

  /// The request may or may not have reached the server.
  bool get unknownOutcome => status == 0 || status >= 500;

  @override
  String toString() => message;
}

class Api {
  static String? _token;

  /// Set by main.dart to return to the login screen when a session ends.
  static void Function()? onSessionExpired;

  static bool get loggedIn => _token != null;

  /// Username of the last login, to pre-fill the login screen.
  static String lastUsername = '';

  static Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token');
    lastUsername = prefs.getString('last_username') ?? '';
  }

  static Future<void> logout() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
  }

  static Future<Map<String, dynamic>> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    request.headers['Content-Type'] = 'application/json';
    final token = _token;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      final streamed = await request.send().timeout(const Duration(seconds: 20));
      response = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException(0, 'Cannot reach the server. Check your internet.');
    }

    Map<String, dynamic> data = {};
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      if (response.statusCode < 400) throw ApiException(500, 'Unexpected reply from server');
    }

    if (response.statusCode >= 400) {
      if (response.statusCode == 401 && token != null && !path.startsWith('/api/auth/')) {
        await logout();
        onSessionExpired?.call();
      }
      throw ApiException(response.statusCode, data['error'] as String? ?? 'Request failed (${response.statusCode})');
    }
    return data;
  }

  static Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    final data = await _send('POST', path, body);
    _token = data['token'] as String;
    lastUsername = body['username'] as String;
    // The password and PIN are never saved on the phone
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', _token!);
    await prefs.setString('last_username', lastUsername);
  }

  static Future<void> login(String username, String password) =>
      _authenticate('/api/auth/login', {'username': username, 'password': password});

  static Future<void> register(String username, String name, String password, String pin, int image) =>
      _authenticate('/api/auth/register',
          {'username': username, 'name': name, 'password': password, 'pin': pin, 'profile_image': image});

  static Future<(User, String?)> me() async {
    final data = await _send('GET', '/api/me');
    final card = data['card'] as Map<String, dynamic>?;
    return (User.fromJson(data['user'] as Map<String, dynamic>), card?['card_number'] as String?);
  }

  static Future<void> updateProfile({String? name, int? image}) =>
      _send('PATCH', '/api/me', {'name': ?name, 'profile_image': ?image});

  static Future<void> changePassword(String current, String next) =>
      _send('POST', '/api/me/password', {'current_password': current, 'new_password': next});

  static Future<void> changePin(String password, String pin) =>
      _send('POST', '/api/me/pin', {'password': password, 'new_pin': pin});

  static Future<User> lookup(String username) async {
    final data = await _send('GET', '/api/users/lookup?username=${Uri.encodeQueryComponent(username)}');
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }

  static Future<Tx> _pay(String path, Map<String, dynamic> body) async {
    final data = await _send('POST', path, body);
    return Tx.fromJson(data['transaction'] as Map<String, dynamic>);
  }

  static Future<Tx> payUsername(String username, int amount, String pin) =>
      _pay('/api/pay/username', {'username': username, 'amount': amount, 'pin': pin});

  static Future<Tx> payQr(String payload, int amount, String pin) =>
      _pay('/api/pay/qr', {'payload': payload, 'amount': amount, 'pin': pin});

  static Future<Tx> payRequest(String payload, String pin) =>
      _pay('/api/pay/qr-request', {'payload': payload, 'pin': pin});

  static Future<Tx> chargeCard(String card, int amount, String pin) =>
      _pay('/api/pay/card', {'card_number': card, 'amount': amount, 'pin': pin});

  static Future<String> myQr() async => (await _send('GET', '/api/qr'))['payload'] as String;

  static Future<String> requestQr(int amount) async =>
      (await _send('POST', '/api/qr/request', {'amount': amount}))['payload'] as String;

  static Future<(User, int?)> decodeQr(String payload) async {
    final data = await _send('POST', '/api/qr/decode', {'payload': payload});
    return (User.fromJson(data['receiver'] as Map<String, dynamic>), data['amount'] as int?);
  }

  static Future<List<Tx>> transactions({int limit = 50, int offset = 0}) async {
    final data = await _send('GET', '/api/transactions?limit=$limit&offset=$offset');
    return (data['transactions'] as List).map((e) => Tx.fromJson(e as Map<String, dynamic>)).toList();
  }
}
