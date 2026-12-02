import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Enforces the layer boundaries described in ARCHITECTURE.md:
/// domain ← application ← data / presentation.
void main() {
  const layers = {'domain', 'application', 'data', 'presentation'};
  const allowed = {
    'domain': {'domain'},
    'application': {'domain', 'application'},
    'data': {'domain', 'application', 'data'},
    'presentation': {'domain', 'application', 'presentation'},
  };
  // Only the composition roots choose concrete data implementations.
  const compositionRoots = {
    'lib/main.dart',
    'lib/presentation/req_vex_app.dart',
  };

  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .map((file) => file.path.replaceAll(r'\', '/'))
      .where((path) => !path.startsWith('lib/third_party/'))
      .toList();

  String? layerOf(String path) {
    final parts = path.split('/');
    return parts.length > 2 && layers.contains(parts[1]) ? parts[1] : null;
  }

  Iterable<String> importsOf(String path) => RegExp(
    r'''^(?:import|export) '([^']+)';''',
    multiLine: true,
  ).allMatches(File(path).readAsStringSync()).map((match) => match[1]!);

  String resolve(String from, String uri) {
    if (uri.startsWith('package:req_vex/')) {
      return 'lib/${uri.substring('package:req_vex/'.length)}';
    }
    final segments = from.split('/')..removeLast();
    for (final part in uri.split('/')) {
      if (part == '..') {
        segments.removeLast();
      } else if (part != '.') {
        segments.add(part);
      }
    }
    return segments.join('/');
  }

  test('lib/ contains only the known layers', () {
    final unknown = sources.where(
      (path) => path != 'lib/main.dart' && layerOf(path) == null,
    );
    expect(unknown, isEmpty);
  });

  test('layers only import the layers beneath them', () {
    final violations = <String>[];
    for (final path in sources) {
      final layer = layerOf(path);
      if (layer == null || compositionRoots.contains(path)) continue;
      for (final uri in importsOf(path)) {
        if (uri.startsWith('dart:') ||
            (uri.startsWith('package:') &&
                !uri.startsWith('package:req_vex/'))) {
          continue;
        }
        final target = layerOf(resolve(path, uri));
        if (target != null && !allowed[layer]!.contains(target)) {
          violations.add('$path → $uri');
        }
      }
    }
    expect(violations, isEmpty);
  });

  test('domain and application stay free of Flutter and I/O', () {
    final violations = <String>[];
    for (final path in sources) {
      final layer = layerOf(path);
      if (layer != 'domain' && layer != 'application') continue;
      for (final uri in importsOf(path)) {
        if (uri == 'dart:io' ||
            uri == 'dart:ui' ||
            uri.startsWith('package:flutter')) {
          violations.add('$path → $uri');
        }
      }
    }
    expect(violations, isEmpty);
  });
}
