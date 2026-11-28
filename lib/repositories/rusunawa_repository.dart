import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../core/token_storage.dart';
import '../models/room_model.dart';

class RusunawaRepository {
  final ApiClient _apiClient = ApiClient();

  String _parseError(DioException e) {
    if (e.response != null && e.response?.data is Map) {
      final data = e.response!.data as Map;
      if (data['errors'] != null && data['errors'] is Map) {
        final errors = data['errors'] as Map;
        final firstKey = errors.keys.first;
        final firstMsg = errors[firstKey];
        if (firstMsg is List && firstMsg.isNotEmpty) {
          return firstMsg.first.toString();
        }
      }
      if (data['message'] != null) {
        return data['message'].toString();
      }
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'Gagal terhubung ke server Laravel. Pastikan php artisan serve aktif & CORS diizinkan.';
    }
    return 'Terjadi kesalahan jaringan (${e.response?.statusCode ?? 'Offline'})';
  }

  Future<void> login(String email, String password) async {
    try {
      final response = await _apiClient.dio.post('/login', data: {
        'email': email,
        'password': password,
      });

      final body = response.data;
      final token = body['token'] ??
          body['access_token'] ??
          (body['data'] is Map ? body['data']['token'] : null);

      if (token != null) {
        await TokenStorage.saveToken(token.toString());
      } else {
        throw Exception('Token tidak ditemukan pada response server.');
      }
    } on DioException catch (e) {
      throw Exception(_parseError(e));
    }
  }

  Future<void> logout() async {
    try {
      await _apiClient.dio.post('/logout');
    } catch (_) {
      // Tetap hapus token lokal meskipun request logout gagal
    } finally {
      await TokenStorage.deleteToken();
    }
  }

  Future<List<RoomModel>> fetchRooms() async {
    try {
      final response = await _apiClient.dio.get('/rooms');
      final body = response.data;

      List rawList = [];
      if (body is List) {
        rawList = body;
      } else if (body is Map && body['data'] is List) {
        rawList = body['data'];
      } else if (body is Map && body['data'] is Map && body['data']['data'] is List) {
        rawList = body['data']['data'];
      }

      return rawList.map((item) => RoomModel.fromJson(item)).toList();
    } on DioException catch (e) {
      throw Exception(_parseError(e));
    }
  }

  Future<String> createBooking({
    required int roomId,
    required String checkInDate,
    required String notes,
  }) async {
    try {
      final response = await _apiClient.dio.post('/bookings', data: {
        'room_id': roomId,
        'check_in_date': checkInDate,
        'notes': notes,
      });

      final body = response.data;
      if (body is Map && body['message'] != null) {
        return body['message'].toString();
      }
      return 'Booking kamar berhasil diajukan!';
    } on DioException catch (e) {
      throw Exception(_parseError(e));
    }
  }
}