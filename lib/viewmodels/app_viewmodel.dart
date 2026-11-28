import 'package:flutter/material.dart';
import '../core/token_storage.dart';
import '../models/room_model.dart';
import '../repositories/rusunawa_repository.dart';

class AppViewModel extends ChangeNotifier {
  final RusunawaRepository _repository = RusunawaRepository();

  bool isAuthenticated = false;
  bool isLoading = false;
  String? errorMessage;
  List<RoomModel> rooms = [];

  Future<void> checkAuthStatus() async {
    final token = await TokenStorage.getToken();
    isAuthenticated = token != null && token.isNotEmpty;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.login(email, password);
      isAuthenticated = true;
      isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    isAuthenticated = false;
    rooms = [];
    notifyListeners();
  }

  Future<void> loadRooms() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      rooms = await _repository.fetchRooms();
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> submitBooking({
    required int roomId,
    required String checkInDate,
    required String notes,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final msg = await _repository.createBooking(
        roomId: roomId,
        checkInDate: checkInDate,
        notes: notes,
      );
      isLoading = false;
      notifyListeners();
      return msg;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return null;
    }
  }
}