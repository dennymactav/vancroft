import 'dart:io';

void main(List<String> args) async {
  final port = args.isNotEmpty ? args[0] : '2000';

  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
    includeLoopback: false,
  );

  // Prefer WiFi-looking interfaces (macOS: en0/en1, Linux/Android: wlan*, Windows: Wi-Fi)
  final wifiName = RegExp(r'(wi-?fi|wlan|wlp|en0|en1)', caseSensitive: false);
  String? ip;

  for (final i in interfaces) {
    if (wifiName.hasMatch(i.name) && i.addresses.isNotEmpty) {
      ip = i.addresses.first.address;
      break;
    }
  }

  // Fallback: any private LAN address
  ip ??= interfaces
      .expand((i) => i.addresses)
      .map((a) => a.address)
      .firstWhere(
        (a) =>
            a.startsWith('192.168.') ||
            a.startsWith('10.') ||
            a.startsWith('172.'),
        orElse: () => '',
      );

  if (ip.isEmpty) {
    stderr.writeln('❌ Error: No Wi-Fi / local IP address found. Are you connected to Wi-Fi?');
    exit(1);
  }

  final newBaseUrl = 'http://$ip:$port';
  final envFile = File('.env');
  final lines = envFile.existsSync() ? envFile.readAsLinesSync() : <String>[];
  var found = false;

  final updatedLines = lines.map((line) {
    // If it's the active API_BASE_URL line (not commented out)
    if (line.trim().startsWith('API_BASE_URL=')) {
      found = true;
      return 'API_BASE_URL=$newBaseUrl';
    }
    return line;
  }).toList();

  if (!found) {
    updatedLines.add('API_BASE_URL=$newBaseUrl');
  }

  envFile.writeAsStringSync('${updatedLines.join('\n')}\n');
  print('✅ Updated .env successfully:');
  print('   Wi-Fi IP    : $ip');
  print('   API_BASE_URL: $newBaseUrl');
}
