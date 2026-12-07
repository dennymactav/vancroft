import 'package:dio/dio.dart';

class ServerClock {
  static DateTime? _syncedWallClock; // Jakarta wall-clock at sync moment
  static final Stopwatch _sw = Stopwatch();
  static Future<void>? _inflight;

  // Reuse one Dio instance (avoids a new connection every call)
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 3),
    ),
  );

  /// Instant, no network. Falls back to Jakarta time from the device clock
  /// if the sync hasn't finished yet.
  static DateTime now() {
    final base = _syncedWallClock;
    if (base == null) return _jakartaFromDevice();
    return base!.add(_sw.elapsed);
  }

  static DateTime _jakartaFromDevice() {
    final j = DateTime.now().toUtc().add(const Duration(hours: 7));
    // Rebuild as a non-UTC wall-clock value, same style as your current code
    return DateTime(j.year, j.month, j.day, j.hour, j.minute, j.second);
  }

  /// Call at app start, and again every so often. Safe to call repeatedly.
  static Future<void> sync() =>
      _inflight ??= _doSync().whenComplete(() => _inflight = null);

  static Future<void> _doSync() async {
    try {
      final res = await _dio.get(
        'https://timeapi.io/api/v1/time/current/zone?timezone=Asia%2FJakarta',
      );
      print('res $res');
      if (res.statusCode == 200) {
        final iso = res.data['date_time'] as String;
        print('iso $iso');
        _syncedWallClock = DateTime.parse(iso.substring(0, 19));
        _sw
          ..reset()
          ..start();
      }
    } catch (_) {
      // keep the previous sync (or the device fallback)
    }
  }

  /// Re-sync in the background if the last sync is old.
  static void refreshIfStale({Duration maxAge = const Duration(minutes: 10)}) {
    if (_syncedWallClock == null || _sw.elapsed > maxAge) {
      sync(); // fire and forget
    }
  }
}
