import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../application/request_failure.dart';
import '../application/request_failure_kind.dart';
import '../application/request_transport.dart';
import '../domain/field.dart';
import '../domain/request_data.dart';
import '../domain/response_data.dart';

class IoRequestTransport implements RequestTransport {
  const IoRequestTransport({this.createClient = HttpClient.new});

  final HttpClient Function() createClient;

  @override
  RequestOperation start(RequestData request) {
    final client = createClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..autoUncompress = true;
    return (
      response: _execute(client, request),
      cancel: () => client.close(force: true),
    );
  }

  Future<ResponseData> _execute(HttpClient client, RequestData request) async {
    try {
      return await _send(client, request).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const RequestFailure(RequestFailureKind.timeout);
    } on HandshakeException {
      throw const RequestFailure(RequestFailureKind.tls);
    } on SocketException catch (error) {
      throw RequestFailure(RequestFailureKind.connection, error.message);
    } on FormatException catch (error) {
      throw RequestFailure(RequestFailureKind.invalid, error.message);
    } catch (error) {
      throw RequestFailure(RequestFailureKind.unknown, error.toString());
    } finally {
      client.close(force: true);
    }
  }

  Future<ResponseData> _send(HttpClient client, RequestData data) async {
    final stopwatch = Stopwatch()..start();
    final request = await client.openUrl(data.method, data.uri);
    request.followRedirects = false;
    for (final field in data.headers) {
      if (field.name.trim().isNotEmpty) {
        request.headers.add(field.name.trim(), field.value);
      }
    }
    if (data.body.isNotEmpty) {
      request.add(utf8.encode(data.body));
    }
    final response = await request.close();
    final headers = <Field>[];
    response.headers.forEach(
      (name, values) =>
          headers.addAll(values.map((value) => Field(name, value))),
    );
    const previewLimit = 1024 * 1024;
    final content = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in response) {
      total += chunk.length;
      final remaining = previewLimit - content.length;
      if (remaining > 0) {
        content.add(
          chunk.length <= remaining ? chunk : chunk.sublist(0, remaining),
        );
      }
    }
    final rawBody = utf8.decode(content.takeBytes(), allowMalformed: true);
    final truncated = total > previewLimit;
    var body = rawBody;
    var isJson = false;
    if (!truncated && rawBody.isNotEmpty) {
      try {
        body = const JsonEncoder.withIndent('  ').convert(jsonDecode(rawBody));
        isJson = true;
      } on FormatException {
        // Keep the original text for non-JSON responses.
      }
    }
    return ResponseData(
      status: response.statusCode,
      reason: response.reasonPhrase,
      elapsed: stopwatch.elapsed,
      bytes: total,
      body: body,
      headers: headers,
      truncated: truncated,
      isJson: isJson,
    );
  }
}
