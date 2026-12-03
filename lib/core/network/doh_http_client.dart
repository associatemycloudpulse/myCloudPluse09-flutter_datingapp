import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Builds an [HttpClient] that keeps the normal hostname connect path (correct
/// TLS SNI for Cloudflare), and only falls back to Cloudflare DNS-over-HTTPS
/// when system DNS fails. DoH talks to `1.1.1.1` by IP so it does not itself
/// depend on broken DNS.
HttpClient createDohFallbackHttpClient() {
  final client = HttpClient();
  client.connectionFactory = (uri, proxyHost, proxyPort) async {
    if (proxyHost != null && proxyPort != null) {
      return Socket.startConnect(proxyHost, proxyPort);
    }
    // Prefer hostname connect so SNI/Host stay correct for Cloudflare/CDN.
    try {
      return await Socket.startConnect(uri.host, uri.port);
    } on SocketException catch (error) {
      debugPrint('Hostname connect failed for ${uri.host}: $error; trying DoH');
      final address = await _resolveViaCloudflareDoh(uri.host);
      return Socket.startConnect(address, uri.port);
    }
  };
  return client;
}

Future<InternetAddress> _resolveViaCloudflareDoh(String host) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.https('1.1.1.1', '/dns-query', {
        'name': host,
        'type': 'A',
      }),
    );
    request.headers.set(HttpHeaders.acceptHeader, 'application/dns-json');
    final response = await request.close().timeout(const Duration(seconds: 12));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw SocketException('DoH HTTP ${response.statusCode} for $host');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw SocketException('DoH returned unexpected JSON for $host');
    }
    final answers = decoded['Answer'];
    if (answers is! List || answers.isEmpty) {
      throw SocketException('DoH returned no A records for $host');
    }
    for (final answer in answers) {
      if (answer is! Map) continue;
      if (answer['type'] == 1 && answer['data'] is String) {
        final ip = answer['data'] as String;
        debugPrint('DoH resolved $host → $ip');
        return InternetAddress(ip);
      }
    }
    throw SocketException('DoH returned no usable A record for $host');
  } finally {
    client.close(force: true);
  }
}
