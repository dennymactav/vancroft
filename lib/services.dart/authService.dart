import 'package:dio/dio.dart';
import 'package:vancroft/services.dart/apiClient.dart';

import 'token_storage.dart';

class AuthService {
  final _dio = ApiClient.instance;

  Future<String> login({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _dio.post(
        '/login',
        data: {'email': email, 'password': password},
      );

      final token = res.data['token'] as String;
      await TokenStorage.set(token); // ← await
      return token;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> logout() async {
    await TokenStorage.clear(); // ← call on logout too
  }

  Exception _handleError(DioException e) {
    final msg = e.response?.data?['message'] ?? e.message ?? 'Unknown error';
    return Exception(msg);
  }
}
