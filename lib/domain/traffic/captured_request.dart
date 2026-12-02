import 'network_connection.dart';

/// One HTTP exchange recorded by the capture engine.
class CapturedRequest {
  const CapturedRequest({
    required this.id,
    this.method = '',
    this.url = '',
    this.scheme = '',
    this.protocol = '',
    this.statusCode,
    this.mimeType = '',
    this.websocket = false,
    this.clientAddress = '',
    this.clientPort,
    this.serverAddress = '',
    this.size = 0,
    this.durationMs,
    this.requestHeaders = '',
    this.requestBody = '',
    this.responseHeaders = '',
    this.responseBody = '',
    this.error = '',
    this.owner,
  });

  final String id;
  final String method;
  final String url;
  final String scheme;
  final String protocol;

  /// Null until the response arrives.
  final int? statusCode;
  final String mimeType;
  final bool websocket;
  final String clientAddress;
  final int? clientPort;
  final String serverAddress;
  final int size;
  final int? durationMs;
  final String requestHeaders;
  final String requestBody;
  final String responseHeaders;
  final String responseBody;
  final String error;

  /// The local process that opened the connection, when known.
  final NetworkConnection? owner;

  String get app => owner?.app ?? 'Unknown';
  bool get hasResponse => statusCode != null;

  CapturedRequest withOwner(NetworkConnection? owner) => CapturedRequest(
    id: id,
    method: method,
    url: url,
    scheme: scheme,
    protocol: protocol,
    statusCode: statusCode,
    mimeType: mimeType,
    websocket: websocket,
    clientAddress: clientAddress,
    clientPort: clientPort,
    serverAddress: serverAddress,
    size: size,
    durationMs: durationMs,
    requestHeaders: requestHeaders,
    requestBody: requestBody,
    responseHeaders: responseHeaders,
    responseBody: responseBody,
    error: error,
    owner: owner,
  );

  /// Finds the TCP connection whose local endpoint is this request's client.
  NetworkConnection? findOwner(Iterable<NetworkConnection> connections) {
    final port = clientPort?.toString() ?? '';
    for (final connection in connections) {
      if (connection.protocol == 'TCP' &&
          (connection.local == '$clientAddress:$port' ||
              connection.local == '[$clientAddress]:$port')) {
        return connection;
      }
    }
    return null;
  }

  bool matchesQuery(String query) =>
      query.isEmpty ||
      [
        app,
        url,
        method,
        statusCode?.toString() ?? '',
        clientAddress,
        serverAddress,
      ].any((value) => value.toLowerCase().contains(query));
}
