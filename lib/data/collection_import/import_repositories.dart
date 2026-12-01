import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../application/collection_import/collection_import.dart';

const _maxBytes = 10 * 1024 * 1024;

Future<String> _readUtf8(Stream<List<int>> stream) async {
  var bytes = 0;
  final bounded = stream.map((chunk) {
    bytes += chunk.length;
    if (bytes > _maxBytes) {
      throw const FormatException('The collection exceeds 10 MB.');
    }
    return chunk;
  });
  try {
    return await utf8.decoder.bind(bounded).join();
  } on FormatException catch (error) {
    throw FormatException(error.message);
  }
}

class PostmanFileImportRepository implements CollectionImportRepository {
  const PostmanFileImportRepository();

  @override
  Future<CollectionDocument> read(String input) async {
    try {
      final text = await _readUtf8(File(input).openRead());
      return (text: text, location: null);
    } on FileSystemException {
      throw const FormatException('Could not read the selected Postman file.');
    }
  }
}

class OpenApiUrlImportRepository implements CollectionImportRepository {
  const OpenApiUrlImportRepository();

  @override
  Future<CollectionDocument> read(String input) async {
    final uri = Uri.tryParse(input.trim());
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      throw const FormatException('Enter a valid HTTP or HTTPS URL.');
    }

    final client = HttpClient();
    try {
      return await _download(client, uri).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const FormatException(
        'Downloading the OpenAPI document timed out.',
      );
    } on IOException {
      throw const FormatException('Could not download the OpenAPI document.');
    } finally {
      client.close(force: true);
    }
  }

  Future<CollectionDocument> _download(HttpClient client, Uri uri) async {
    final request = await client.getUrl(uri);
    request.headers.set(
      HttpHeaders.acceptHeader,
      'application/json, application/yaml, text/yaml, */*',
    );
    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException('The URL returned HTTP ${response.statusCode}.');
    }
    final location = response.redirects.fold(
      uri,
      (previous, redirect) => previous.resolveUri(redirect.location),
    );
    return (text: await _readUtf8(response), location: location);
  }
}

class TextImportRepository implements CollectionImportRepository {
  const TextImportRepository();

  @override
  Future<CollectionDocument> read(String input) async {
    if (input.length > _maxBytes || utf8.encode(input).length > _maxBytes) {
      throw const FormatException('The collection exceeds 10 MB.');
    }
    return (text: input, location: null);
  }
}
