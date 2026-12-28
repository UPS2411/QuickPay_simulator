import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const baseUrl = 'https://quickpay-api.utkarsh-2428it849.workers.dev';

class ApiException implements Exception {
  ApiException(this.status, this.message);

  final int status;
  final String message;

  @override
  String toString() => message;
}

/// All server calls go through here. Add new endpoints at the bottom.
class Api {
  static String? _token;

  static bool get loggedIn => _token != null;

  static Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token');
  }

  static Future<void> _saveToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
  }

  static Future<void> logout() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
  }

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    request.headers['Content-Type'] = 'application/json';
    if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      final streamed = await request.send().timeout(const Duration(seconds: 20));
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      // A payment may still have gone through, so tell the user to check
      throw ApiException(0, 'No reply from server. Check history before retrying.');
    }

    Map<String, dynamic> data = {};
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {}

    if (response.statusCode >= 400) {
      throw ApiException(
        response.statusCode,
        data['error'] as String? ?? 'Request failed (${response.statusCode})',
      );
    }
    return data;
  }

  // Accounts
  static Future<void> login(String username, String password) async {
    final data = await _send('POST', '/api/auth/login', {
      'username': username,
      'password': password,
    });
    await _saveToken(data['token'] as String);
  }

  static Future<void> register(String username, String name, String password, String pin) async {
    final data = await _send('POST', '/api/auth/register', {
      'username': username,
      'name': name,
      'password': password,
      'pin': pin,
    });
    await _saveToken(data['token'] as String);
  }

  static Future<Map<String, dynamic>> me() => _send('GET', '/api/me');

  // Payments
  static Future<void> payUsername(String username, int amount, String pin) =>
      _send('POST', '/api/pay/username', {'username': username, 'amount': amount, 'pin': pin});

  static Future<void> payQr(String payload, int amount, String pin) =>
      _send('POST', '/api/pay/qr', {'payload': payload, 'amount': amount, 'pin': pin});

  static Future<void> payRequest(String payload, String pin) =>
      _send('POST', '/api/pay/qr-request', {'payload': payload, 'pin': pin});

  static Future<void> chargeCard(String cardNumber, int amount, String pin) =>
      _send('POST', '/api/pay/card', {'card_number': cardNumber, 'amount': amount, 'pin': pin});

  // QR
  static Future<String> myQr() async => (await _send('GET', '/api/qr'))['payload'] as String;

  static Future<String> requestQr(int amount) async =>
      (await _send('POST', '/api/qr/request', {'amount': amount}))['payload'] as String;

  static Future<Map<String, dynamic>> decodeQr(String payload) =>
      _send('POST', '/api/qr/decode', {'payload': payload});

  // History
  static Future<List<dynamic>> transactions() async =>
      (await _send('GET', '/api/transactions'))['transactions'] as List<dynamic>;
}
