import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

import '../../domain/entities/share_payload.dart';

const shareUriScheme = 'whateating';
const sharePathPayload = '/payload';
const sharePathPing = '/ping';

String buildShareUri(String host, int port) =>
    '$shareUriScheme://share?host=$host&port=$port';

class ShareEndpoint {
  const ShareEndpoint({required this.host, required this.port});

  final String host;
  final int port;

  String get baseUrl => 'http://$host:$port';

  static ShareEndpoint? tryParse(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null) return null;
    if (uri.scheme == shareUriScheme) {
      final host = uri.queryParameters['host'];
      final port = int.tryParse(uri.queryParameters['port'] ?? '');
      if (host == null || host.isEmpty || port == null) return null;
      return ShareEndpoint(host: host, port: port);
    }
    if (uri.scheme == 'http' && uri.host.isNotEmpty && uri.hasPort) {
      return ShareEndpoint(host: uri.host, port: uri.port);
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ShareEndpoint && other.host == host && other.port == port;

  @override
  int get hashCode => Object.hash(host, port);

  @override
  String toString() => '$host:$port';
}

Handler buildShareHandler(SharePayload payload) => (Request request) {
  if (request.method != 'GET') {
    return Response(405, body: 'method not allowed');
  }
  final json = switch (request.url.path) {
    'ping' => <String, Object?>{
      'version': payload.version,
      'range': payload.range.code,
      'start': _dateOnly(payload.start),
      'end': _dateOnly(payload.end),
      'entryCount': payload.entries.length,
      'dishCount': payload.dishes.length,
    },
    'payload' => payload.toJson(),
    _ => null,
  };
  if (json == null) {
    return Response.notFound('not found');
  }
  return Response.ok(
    jsonEncode(json),
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
};

String _dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class ShareServer {
  ShareServer._(this._server, this.payload);

  final HttpServer _server;
  final SharePayload payload;

  int get port => _server.port;

  String get bindHost => _server.address.address;

  ShareEndpoint endpointFor(String host) =>
      ShareEndpoint(host: host, port: port);

  Future<void> close() => _server.close(force: true);
}

Future<ShareServer> startShareServer(
  SharePayload payload, {
  InternetAddress? bindAddress,
  int port = 0,
}) async {
  final server = await shelf_io.serve(
    buildShareHandler(payload),
    bindAddress ?? InternetAddress.anyIPv4,
    port,
  );
  return ShareServer._(server, payload);
}

class ShareClient {
  const ShareClient(this.endpoint, {this.timeout = const Duration(seconds: 15)});

  final ShareEndpoint endpoint;
  final Duration timeout;

  Uri _uri(String path) => Uri.parse('${endpoint.baseUrl}/$path');

  Future<SharePayload> fetchPayload() async {
    final decoded = await _getJson('payload');
    return SharePayload.fromJson(decoded);
  }

  Future<ShareSummary> fetchSummary() async {
    final decoded = await _getJson('ping');
    final entryCount = decoded['entryCount'];
    final dishCount = decoded['dishCount'];
    if (entryCount is! int || dishCount is! int) {
      throw const FormatException('对端返回的摘要字段不完整');
    }
    return ShareSummary(
      version: decoded['version'] as int,
      range: ShareRange.fromCode(decoded['range'] as String),
      start: DateTime.parse(decoded['start'] as String),
      end: DateTime.parse(decoded['end'] as String),
      entryCount: entryCount,
      dishCount: dishCount,
    );
  }

  Future<Map<String, Object?>> _getJson(String path) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(_uri(path)).timeout(timeout);
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('对端返回状态码 ${response.statusCode}');
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('对端返回的不是 JSON 对象');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }
}

class ShareSummary {
  const ShareSummary({
    required this.version,
    required this.range,
    required this.start,
    required this.end,
    required this.entryCount,
    required this.dishCount,
  });

  final int version;
  final ShareRange range;
  final DateTime start;
  final DateTime end;
  final int entryCount;
  final int dishCount;
}
