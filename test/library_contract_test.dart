import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

Iterable<File> _dartFiles(String path) => Directory(path)
    .listSync(recursive: true, followLinks: false)
    .whereType<File>()
    .where((file) => file.path.endsWith('.dart'));

Iterable<String> _imports(File file) sync* {
  final directives = RegExp(
    r'''^\s*(?:import|export|part)\s+([^;]+);''',
    multiLine: true,
  );
  final strings = RegExp('''["']([^"']+)["']''');
  for (final directive in directives.allMatches(file.readAsStringSync())) {
    for (final uri in strings.allMatches(directive[1]!)) {
      yield uri[1]!;
    }
  }
}

void main() {
  test('shiori_recommend has zero runtime dependencies and one entry', () {
    final manifest = loadYaml(File('pubspec.yaml').readAsStringSync()) as Map;
    expect(manifest['dependencies'], isNull);
    expect(
      Directory('lib')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .map((f) => f.uri.pathSegments.last)
          .toList(),
      ['shiori_recommend.dart'],
    );
    final root = Directory('lib').absolute.uri;
    for (final file in _dartFiles('lib')) {
      for (final uri in _imports(file)) {
        final local = file.absolute.uri.resolve(uri);
        expect(
          uri.startsWith('dart:math') ||
              uri.startsWith('dart:collection') ||
              uri.startsWith('dart:core') ||
              local.toString().startsWith(root.toString()),
          isTrue,
          reason: '${file.path} uses disallowed import $uri',
        );
      }
    }
  });

  test('tests import only the public barrel', () {
    final lib = Directory('lib').absolute.uri.toString();
    for (final file in _dartFiles('test')) {
      for (final uri in _imports(file)) {
        if (uri.startsWith('package:shiori_recommend/')) {
          expect(
            uri,
            'package:shiori_recommend/shiori_recommend.dart',
            reason: file.path,
          );
        } else {
          expect(
            file.absolute.uri.resolve(uri).toString(),
            isNot(startsWith(lib)),
            reason: file.path,
          );
        }
      }
    }
  });
}
