import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'http://10.140.214.55:8000/api';

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  static Future<Map<String, String>> _headers({bool auth = false}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (auth) {
      final token = await getToken();
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  static Map<String, dynamic> _decodeResponse(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        if (res.statusCode >= 400 && decoded['status'] == null) {
          decoded['status'] = false;
        }
        return decoded;
      }
      return {
        'status': res.statusCode >= 200 && res.statusCode < 300,
        'message': res.body,
      };
    } catch (_) {
      return {
        'status': false,
        'message': 'Respons server tidak valid (HTTP ${res.statusCode}).',
      };
    }
  }

  static Future<Map<String, dynamic>> login(String login, String password) async {
    final res = await http.post(
      Uri.parse('$baseUrl/login'),
      headers: await _headers(),
      body: jsonEncode({'login': login, 'password': password}),
    );
    final data = _decodeResponse(res);
    if (res.statusCode == 200 && data['status'] == true && data['token'] != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', data['token'].toString());
    }
    return data;
  }

  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String nim,
    required String jurusan,
    required String phone,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/register'),
      headers: await _headers(),
      body: jsonEncode({
        'name': name,
        'email': email,
        'password': password,
        'nim': nim,
        'jurusan': jurusan,
        'phone': phone,
      }),
    );
    final data = _decodeResponse(res);
    if (res.statusCode == 201 && data['status'] == true && data['token'] != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', data['token'].toString());
    }
    return data;
  }

  static Future<void> logout() async {
    try {
      await http.post(Uri.parse('$baseUrl/logout'), headers: await _headers(auth: true));
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
  }

  static Future<Map<String, dynamic>> getMe() async {
    final res = await http.get(Uri.parse('$baseUrl/me'), headers: await _headers(auth: true));
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> getStats() async {
    final res = await http.get(Uri.parse('$baseUrl/stats'), headers: await _headers(auth: true));
    return _decodeResponse(res);
  }

  static Future<List<dynamic>> getRooms() async {
    final res = await http.get(Uri.parse('$baseUrl/rooms'), headers: await _headers());
    final data = _decodeResponse(res);
    return (data['data'] as List<dynamic>?) ?? [];
  }

  static Future<Map<String, dynamic>> createRoom(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/rooms'),
      headers: await _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> updateRoomImage(int roomId, String imageBase64) async {
    final res = await http.post(
      Uri.parse('$baseUrl/rooms/$roomId/image'),
      headers: await _headers(auth: true),
      body: jsonEncode({'image_base64': imageBase64}),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> toggleRoomStatus(int roomId) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/rooms/$roomId/toggle'),
      headers: await _headers(auth: true),
    );
    return _decodeResponse(res);
  }

  static Future<List<dynamic>> getAnnouncements() async {
    final res = await http.get(Uri.parse('$baseUrl/announcements'), headers: await _headers());
    final data = _decodeResponse(res);
    return (data['data'] as List<dynamic>?) ?? [];
  }

  static Future<Map<String, dynamic>> createAnnouncement({
    required String title,
    required String category,
    required String content,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/announcements'),
      headers: await _headers(auth: true),
      body: jsonEncode({'title': title, 'category': category, 'content': content}),
    );
    return _decodeResponse(res);
  }

  static Future<List<dynamic>> getBookings() async {
    final res = await http.get(Uri.parse('$baseUrl/bookings'), headers: await _headers(auth: true));
    final data = _decodeResponse(res);
    return (data['data'] as List<dynamic>?) ?? [];
  }

  static Future<Map<String, dynamic>> createBooking({
    required int roomId,
    required String checkInDate,
    required int durationMonths,
    String? notes,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/bookings'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'room_id': roomId,
        'check_in_date': checkInDate,
        'duration_months': durationMonths,
        'notes': notes,
      }),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> payBooking(
    int bookingId,
    String paymentMethod, {
    String? paymentReference,
    String? proofBase64,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/bookings/$bookingId/pay'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'payment_method': paymentMethod,
        'payment_reference': paymentReference,
        'proof_base64': proofBase64,
      }),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> verifyPayment(int bookingId, String action) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/bookings/$bookingId/verify-payment'),
      headers: await _headers(auth: true),
      body: jsonEncode({'action': action}),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> updateBookingStatus(int bookingId, String status) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/bookings/$bookingId/status'),
      headers: await _headers(auth: true),
      body: jsonEncode({'status': status}),
    );
    return _decodeResponse(res);
  }

  static Future<List<dynamic>> getReports() async {
    final res = await http.get(Uri.parse('$baseUrl/reports'), headers: await _headers(auth: true));
    final data = _decodeResponse(res);
    return (data['data'] as List<dynamic>?) ?? [];
  }

  static Future<Map<String, dynamic>> createReport({
    required String roomNumber,
    required String title,
    required String description,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/reports'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'room_number': roomNumber,
        'title': title,
        'description': description,
      }),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> updateReportStatus(int reportId, String status) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/reports/$reportId/status'),
      headers: await _headers(auth: true),
      body: jsonEncode({'status': status}),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$baseUrl/profile'),
      headers: await _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> changePassword(String oldPassword, String newPassword) async {
    final res = await http.put(
      Uri.parse('$baseUrl/password'),
      headers: await _headers(auth: true),
      body: jsonEncode({'old_password': oldPassword, 'new_password': newPassword}),
    );
    return _decodeResponse(res);
  }

  static Future<List<dynamic>> getResidents() async {
    final res = await http.get(Uri.parse('$baseUrl/residents'), headers: await _headers(auth: true));
    final data = _decodeResponse(res);
    return (data['data'] as List<dynamic>?) ?? [];
  }

  static Future<Map<String, dynamic>> deleteResident(int userId) async {
    final res = await http.delete(
      Uri.parse('$baseUrl/residents/$userId'),
      headers: await _headers(auth: true),
    );
    return _decodeResponse(res);
  }
}
