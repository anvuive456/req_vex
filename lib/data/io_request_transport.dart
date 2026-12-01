import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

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
    final uri = data.uri;
    final fields = data.bodyFields.where(
      (field) => field.name.trim().isNotEmpty,
    );
    final text = switch (data.bodyMode) {
      RequestBodyMode.raw || RequestBodyMode.json => data.body,
      RequestBodyMode.formData => '',
      RequestBodyMode.urlEncoded =>
        fields
            .where((field) => field.type == RequestBodyFieldType.text)
            .map(
              (field) =>
                  '${Uri.encodeQueryComponent(field.name)}=${Uri.encodeQueryComponent(field.value)}',
            )
            .join('&'),
    };
    if (data.bodyMode == RequestBodyMode.json && text.isNotEmpty) {
      try {
        jsonDecode(text);
      } on FormatException {
        throw const FormatException('Request body is not valid JSON.');
      }
    }
    final multipart = data.bodyMode == RequestBodyMode.formData
        ? await _multipart(data.method, uri, fields)
        : null;
    final bodyStream = multipart?.finalize();

    final request = await client.openUrl(data.method, uri);
    request.followRedirects = false;
    for (final field in data.headers) {
      final name = field.name.trim();
      if (name.isEmpty) continue;
      if (multipart != null &&
          (name.toLowerCase() == HttpHeaders.contentTypeHeader ||
              name.toLowerCase() == HttpHeaders.contentLengthHeader)) {
        continue;
      }
      request.headers.add(name, field.value);
    }
    if (multipart != null) {
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        multipart.headers[HttpHeaders.contentTypeHeader]!,
      );
      request.contentLength = multipart.contentLength;
      await request.addStream(bodyStream!);
    } else {
      final contentType = switch (data.bodyMode) {
        RequestBodyMode.json => 'application/json',
        RequestBodyMode.urlEncoded => 'application/x-www-form-urlencoded',
        _ => null,
      };
      if (contentType != null &&
          request.headers[HttpHeaders.contentTypeHeader] == null) {
        request.headers.set(HttpHeaders.contentTypeHeader, contentType);
      }
      if (text.isNotEmpty) request.add(utf8.encode(text));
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
      rawBody: rawBody,
      headers: headers,
      truncated: truncated,
      isJson: isJson,
      sourceUri: uri,
    );
  }

  Future<http.MultipartRequest> _multipart(
    String method,
    Uri uri,
    Iterable<RequestBodyField> fields,
  ) async {
    final multipart = http.MultipartRequest(method, uri);
    for (final field in fields) {
      if (field.type == RequestBodyFieldType.text) {
        multipart.files.add(
          http.MultipartFile.fromString(field.name, field.value),
        );
        continue;
      }
      if (field.filePath.isEmpty) {
        throw FormatException('Choose a file for "${field.name}".');
      }
      try {
        multipart.files.add(
          await http.MultipartFile.fromPath(field.name, field.filePath),
        );
      } on FileSystemException {
        throw FormatException(
          'Could not read the file for "${field.name}". Choose it again.',
        );
      }
    }
    return multipart;
  }
}
