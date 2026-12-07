import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:vancroft/services.dart/token_storage.dart';

class ApiClient {
  static String get _baseUrl {
    final envUrl = dotenv.env['API_BASE_URL'];
    if (envUrl != null && envUrl.isNotEmpty) {
      return envUrl;
    }
    return Platform.isAndroid
        ? 'http://10.0.2.2:2000'
        : 'http://localhost:2000';
  }

  static final Dio _dio =
      Dio(
          BaseOptions(
            baseUrl: _baseUrl,
            connectTimeout: const Duration(seconds: 10),
            //receiveTimeout: const Duration(seconds: 30),
            receiveTimeout: const Duration(seconds: 10),
            sendTimeout: const Duration(seconds: 10),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        )
        // log every request/response in debug mode
        // ..interceptors.add(
        //   PrettyDioLogger(requestHeader: true, responseBody: true),
        // )
        // auto-attach Bearer token from storage
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final token = TokenStorage.get();
              options.headers['Authorization'] = 'Bearer $token';
              return handler.next(options);
            },
            onError: (error, handler) {
              if (error.response?.statusCode == 401) {
                TokenStorage.clear(); // force re-login
              }
              return handler.next(error);
            },
          ),
        );

  static Dio get instance => _dio;
}
