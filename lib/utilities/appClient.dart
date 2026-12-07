import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:vancroft/utilities/device_env.dart';
import 'package:vancroft/utilities/shared_pref.dart';
import 'package:intl/intl.dart';

// ── Secure Token Storage ─────────────────────────────────────────────
// Tokens are encrypted at rest via FlutterSecureStorage
// (Keychain on iOS, EncryptedSharedPreferences on Android).
final secureStorage = FlutterSecureStorage();

Future<void> saveTokens(String accessToken, String refreshToken) async {
  await secureStorage.write(key: 'access_token', value: accessToken);
  await secureStorage.write(key: 'refresh_token', value: refreshToken);
}

Future<void> saveAccessToken(String accessToken) async {
  await secureStorage.write(key: 'access_token', value: accessToken);
}

Future<String?> getAccessToken() => secureStorage.read(key: 'access_token');
Future<String?> getRefreshToken() => secureStorage.read(key: 'refresh_token');

Future<void> clearTokens() async {
  await secureStorage.delete(key: 'access_token');
  await secureStorage.delete(key: 'refresh_token');
}

// ── Secure API Client ────────────────────────────────────────────────
class ApiClient {
  final Dio _dio = Dio();
  bool _isRefreshing = false;
  final bool _isPhysicalDevice = bool.fromEnvironment('IS_PHYSICAL_DEVICE');

  /// Public static version so other services (e.g. WebSocket) can reuse
  /// the same base-URL resolution logic.
  static String resolveBaseUrl() {
    String envUrl = '${dotenv.env['API_BASE_URL']}';

    // Release build or real phone: use the URL from .env
    if (kReleaseMode || DeviceEnv.isPhysicalDevice) {
      if (envUrl == null || envUrl.isEmpty) {
        throw StateError('API_BASE_URL is missing in .env');
      }
      return envUrl;
    }

    // Debug on emulator/simulator
    return Platform.isAndroid
        ? 'http://10.0.2.2:2000'
        : 'http://localhost:2000';
  }

  static String formatPrice(
    num amount, {
    String locale = 'id_ID',
    String symbol = 'Rp ',
    int decimalDigits = 0,
  }) {
    return NumberFormat.currency(
      locale: locale,
      symbol: symbol,
      decimalDigits: decimalDigits,
    ).format(amount);
  }

  // ── Date Formatting ────────────────────────────────────────────────
  /// For showing dates in the UI, e.g. "20 Nov 2026".
  static String formatDate(
    DateTime date, {
    String pattern = 'dd MMM yyyy',
    String? locale,
  }) => DateFormat(pattern, locale).format(date.toLocal());

  /// For showing date and time, e.g. "20 No

  /// Parses an API date string (ISO 8601) and returns a formatted string.
  /// Returns [fallback] if the value is null or invalid.
  static String formatApiDate(
    String? value, {
    String pattern = 'dd MMM yyyy',
    String fallback = '-',
    String? locale,
  }) {
    if (value == null || value.isEmpty) return fallback;

    final parsed = DateTime.tryParse(value);
    if (parsed == null) return fallback;

    return DateFormat(pattern, locale).format(parsed.toLocal());
  }

  static Future<DateTime> fetchNow() async {
    var iso;
    try {
      // Separate Dio: no baseUrl, no auth interceptor (don't leak your token to a 3rd party)
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 2),
          receiveTimeout: const Duration(seconds: 2),
        ),
      );

      final res = await dio.get(
        'https://timeapi.io/api/v1/time/current/zone?timezone=Asia%2FJakarta',
      );
      print('res time ${res.data}');

      if (res.statusCode == 200) {
        // Dio already decodes JSON, so res.data is a Map. No jsonDecode needed.
        iso = res.data['date_time'] as String;
        // "2026-11-21T14:30:00.123456+07:00" -> keep wall-clock part only
        return DateTime.parse(iso.substring(0, 19));
      }
    } catch (_) {
      // network error / timeout -> fall through
    }
    return DateTime.parse(iso.substring(0, 19));
    //return DateTime.now(); // fallback to device time
  }

  static String resolveFileUrl(String path) {
    final base = Uri.parse(resolveBaseUrl());

    if (path.startsWith('http://') || path.startsWith('https://')) {
      final u = Uri.parse(path);
      return u
          .replace(scheme: base.scheme, host: base.host, port: base.port)
          .toString();
    }

    final clean = path.startsWith('/') ? path.substring(1) : path;
    return '${base.origin}/$clean';
  }

  /// Private delegate kept for backward compatibility within this class.
  String _resolveBaseUrl() => resolveBaseUrl();

  ApiClient() {
    final _url = _resolveBaseUrl();
    //  debugPrint('physical=$_isPhysicalDevice  baseUrl=$_url');
    _dio.options
      ..baseUrl = _url
      ..connectTimeout = const Duration(seconds: 10)
      ..receiveTimeout = const Duration(seconds: 10)
      ..sendTimeout = const Duration(seconds: 10)
      // ── Secure default headers ────────────────────────────────────
      ..headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

    _dio.interceptors.add(
      InterceptorsWrapper(
        // ── Attach Bearer token from secure storage ─────────────────
        onRequest: (options, handler) async {
          try {
            // Prefer token from secure storage first
            String? token = await getAccessToken();

            // Fallback: try SharedPreferences for backward compatibility
            if (token == null || token.isEmpty) {
              final sprefs = SharePreferences();
              final userData = await sprefs.getPrefsUser();
              if (userData.containsKey('token')) {
                token = userData['token'];
              } else if (userData.containsKey('access_token')) {
                token = userData['access_token'];
              }
              // Migrate token to secure storage if found in SharedPrefs
              if (token != null && token.isNotEmpty) {
                await saveAccessToken(token);
              }
            }

            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          } catch (e) {
            // Only log in debug mode — never leak in production
            if (kDebugMode) {
              // debugPrint('⚠️ Token attach failed: $e');
            }
          }

          // Debug logging — only in debug builds
          if (kDebugMode) {
            //  debugPrint('→ ${options.method} ${options.uri}');
          }

          return handler.next(options);
        },

        // ── Handle 401 with automatic token refresh ─────────────────
        onError: (DioException error, handler) async {
          if (kDebugMode) {
            debugPrint(
              '✖ ${error.response?.statusCode} '
              '${error.requestOptions.uri}',
            );
          }

          if (error.response?.statusCode == 401 && !_isRefreshing) {
            final refreshed = await _refreshToken();

            if (refreshed) {
              // Retry the original request with the new token
              final newToken = await getAccessToken();
              error.requestOptions.headers['Authorization'] =
                  'Bearer $newToken';

              try {
                final retryResponse = await _dio.fetch(error.requestOptions);
                return handler.resolve(retryResponse);
              } on DioException catch (retryError) {
                return handler.next(retryError);
              }
            }
          }

          return handler.next(error);
        },
      ),
    );
  }

  // ── Token Refresh ──────────────────────────────────────────────────
  Future<bool> _refreshToken() async {
    _isRefreshing = true;
    try {
      final refreshToken = await getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await _clearSession();
        return false;
      }

      final response = await Dio(
        BaseOptions(
          baseUrl: _dio.options.baseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      ).post('/api/auth/refresh-token', data: {'refresh_token': refreshToken});

      final data = response.data;
      if (data['access_token'] != null) {
        await saveTokens(
          data['access_token'],
          data['refresh_token'] ?? refreshToken,
        );
        return true;
      }
      return false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('⚠️ Token refresh failed: $e');
      }
      await _clearSession();
      return false;
    } finally {
      _isRefreshing = false;
    }
  }

  /// Clears all stored credentials on auth failure.
  Future<void> _clearSession() async {
    await clearTokens();
    final sprefs = SharePreferences();
    await sprefs.removeAll();
  }

  // ── HTTP Methods ───────────────────────────────────────────────────
  Future<Response> get(String path) async {
    return await _dio.get(path);
  }

  Future<Response> getParam(
    String path,
    Map<String, dynamic> param, {
    CancelToken? cancelToken,
  }) async {
    return await _dio.get(
      path,
      queryParameters: param,
      cancelToken: cancelToken,
    );
  }

  Future<Response> post(
    String path,
    dynamic data, {
    CancelToken? cancelToken,
  }) async {
    return await _dio.post(path, data: data, cancelToken: cancelToken);
  }

  Future<Response> put(
    String path,
    dynamic data,
    CancelToken? cancelToken,
  ) async {
    return await _dio.put(path, data: data, cancelToken: cancelToken);
  }

  /// POSTs a ready-made FormData (multipart/form-data).
  Future<Response> postForm(
    String path,
    FormData formData, {
    CancelToken? cancelToken,
    void Function(int sent, int total)? onProgress,
  }) async {
    return await _dio.post(
      path,
      data: formData,
      cancelToken: cancelToken,
      onSendProgress: onProgress,
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(minutes: 2),
        receiveTimeout: const Duration(minutes: 2),
      ),
    );
  }

  /// PUTs a ready-made FormData (multipart/form-data).
  Future<Response> putForm(
    String path,
    FormData formData, {
    CancelToken? cancelToken,
    void Function(int sent, int total)? onProgress,
  }) async {
    return await _dio.put(
      path,
      data: formData,
      cancelToken: cancelToken,
      onSendProgress: onProgress,
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(minutes: 2),
        receiveTimeout: const Duration(minutes: 2),
      ),
    );
  }

  Future<Response> uploadFiles(
    String path,
    List<File> files, {
    String fieldName = 'files',
    Map<String, dynamic>? extraFields,
    CancelToken? cancelToken,
    void Function(int sent, int total)? onProgress,
  }) async {
    final formData = FormData.fromMap({...?extraFields});
    for (final f in files) {
      formData.files.add(
        MapEntry(
          fieldName,
          await MultipartFile.fromFile(
            f.path,
            filename: f.path.split(Platform.pathSeparator).last,
          ),
        ),
      );
    }

    return await _dio.post(
      path,
      data: formData,
      cancelToken: cancelToken,
      onSendProgress: onProgress,
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
  }

  Future<Response> delete(String path) async {
    return await _dio.delete(path);
  }

  /// Extracts a human-readable error message from a [DioException].
  String extractMessage(DioException e) {
    if (e.response?.data is Map && e.response!.data.containsKey('message')) {
      return e.response!.data['message'];
    }
    return e.message ?? 'Unknown error';
  }
}
