import 'dart:io';

import 'package:anyam_codegen/anyam_codegen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  final templates = Directory('../../templates');

  setUp(() async {
    root = await Directory.systemTemp.createTemp('anyam-generator-test-');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'creates a complete project and runs the generation lifecycle',
    () async {
      final commands = <String>[];
      final generator = FlutterProjectGenerator(
        templateRoot: templates,
        commandRunner: (executable, arguments, {workingDirectory}) async {
          commands.add('$executable ${arguments.join(' ')}');
          return ProcessResult(1, 0, '', '');
        },
      );
      final destination = Directory('${root.path}/hello_flutter');

      final result = await generator.generate(
        FlutterProjectOptions(
          app: const FlutterAppOptions(
            name: 'hello_flutter',
            displayName: 'Hello Flutter',
            description: 'A generated application.',
          ),
          destination: destination,
        ),
      );

      expect(await destination.exists(), isTrue);
      expect(result.generatedFiles, greaterThan(0));
      expect(await File('${destination.path}/lib/main.dart').exists(), isTrue);
      expect(await File('${destination.path}/pubspec.yaml').exists(), isTrue);
      expect(commands.map((value) => value.split(' ').first), [
        'flutter',
        'dart',
        'flutter',
        'flutter',
        'flutter',
      ]);
      expect(commands[0], contains('--platforms=android,ios,web'));
    },
  );

  test('does not overwrite an existing destination', () async {
    final destination = Directory('${root.path}/existing');
    await destination.create();
    await File('${destination.path}/keep.txt').writeAsString('keep');
    final generator = FlutterProjectGenerator(
      templateRoot: templates,
      commandRunner:
          (_, __, {workingDirectory}) async => ProcessResult(1, 0, '', ''),
    );

    await expectLater(
      generator.generate(
        FlutterProjectOptions(
          app: const FlutterAppOptions(name: 'safe_app'),
          destination: destination,
        ),
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(await File('${destination.path}/keep.txt').readAsString(), 'keep');
  });

  test('removes the staging directory when a command fails', () async {
    var calls = 0;
    final generator = FlutterProjectGenerator(
      templateRoot: templates,
      commandRunner: (_, __, {workingDirectory}) async {
        calls++;
        return ProcessResult(1, calls == 1 ? 1 : 0, '', 'failed');
      },
    );
    final destination = Directory('${root.path}/failed_app');

    await expectLater(
      generator.generate(
        FlutterProjectOptions(
          app: const FlutterAppOptions(name: 'failed_app'),
          destination: destination,
        ),
      ),
      throwsA(isA<FlutterGenerationException>()),
    );
    expect(await destination.exists(), isFalse);
    expect(root.listSync(), isEmpty);
  });
}
