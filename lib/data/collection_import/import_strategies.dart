import 'dart:convert';

import 'package:yaml/yaml.dart';

import '../../application/collection_import/collection_import.dart';
import 'import_repositories.dart';
import 'openapi_collection_decoder.dart';
import 'postman_collection_decoder.dart';

const defaultCollectionImporter = CollectionImporter({
  CollectionImportSource.postman: PostmanImportStrategy(),
  CollectionImportSource.url: OpenApiUrlImportStrategy(),
  CollectionImportSource.text: TextImportStrategy(),
});

class PostmanImportStrategy implements CollectionImportStrategy {
  const PostmanImportStrategy([
    this.repository = const PostmanFileImportRepository(),
  ]);

  final CollectionImportRepository repository;

  @override
  Future<ImportedCollection> load(String input) async {
    final document = await repository.read(input);
    final Object? value;
    try {
      value = jsonDecode(document.text.trim());
    } on FormatException {
      throw const FormatException('The selected file is not valid JSON.');
    }
    return const PostmanCollectionDecoder().decode(value);
  }
}

class OpenApiUrlImportStrategy implements CollectionImportStrategy {
  const OpenApiUrlImportStrategy([
    this.repository = const OpenApiUrlImportRepository(),
  ]);

  final CollectionImportRepository repository;

  @override
  Future<ImportedCollection> load(String input) async {
    final document = await repository.read(input);
    return const OpenApiCollectionDecoder().decode(
      _parseStructuredText(document.text),
      location: document.location,
    );
  }
}

class TextImportStrategy implements CollectionImportStrategy {
  const TextImportStrategy([this.repository = const TextImportRepository()]);

  final CollectionImportRepository repository;

  @override
  Future<ImportedCollection> load(String input) async {
    final document = await repository.read(input);
    final value = _parseStructuredText(document.text);
    if (value is Map && value.containsKey('openapi')) {
      return const OpenApiCollectionDecoder().decode(value);
    }
    if (value is Map &&
        value.containsKey('info') &&
        value.containsKey('item')) {
      return const PostmanCollectionDecoder().decode(value);
    }
    throw const FormatException(
      'Paste a Postman collection or OpenAPI 3 document.',
    );
  }
}

Object? _parseStructuredText(String text) {
  final trimmed = text.trim();
  try {
    return jsonDecode(trimmed);
  } on FormatException {
    try {
      return loadYaml(trimmed);
    } on YamlException {
      throw const FormatException(
        'The document contains invalid JSON or YAML.',
      );
    }
  }
}
