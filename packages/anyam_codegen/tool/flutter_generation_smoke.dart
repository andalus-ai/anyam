import 'dart:io';

import 'package:anyam_codegen/anyam_codegen.dart';

Future<void> main() async {
  final templates = Directory('../../templates');
  if (!await templates.exists()) {
    throw StateError('Template directory not found: ${templates.path}');
  }

  final root = await Directory.systemTemp.createTemp('anyam-flutter-smoke-');
  final destination = Directory('${root.path}/smoke_app');
  try {
    final result = await FlutterProjectGenerator(
      templateRoot: templates,
    ).generate(
      FlutterProjectOptions(
        app: const FlutterAppOptions(
          name: 'anyam_smoke_app',
          displayName: 'Anyam Smoke App',
          description:
              'Generated during the Anyam Flutter codegen CI smoke test.',
        ),
        destination: destination,
        platforms: const {'web'},
      ),
    );

    stdout.writeln(
      'Generated ${result.generatedFiles} files in ${result.directory.path}',
    );

    final build = await Process.run('flutter', [
      'build',
      'web',
    ], workingDirectory: destination.path);
    stdout.write(build.stdout);
    stderr.write(build.stderr);
    if (build.exitCode != 0) {
      throw ProcessException(
        'flutter',
        ['build', 'web'],
        'Generated project web build failed.',
        build.exitCode,
      );
    }

    if (!await File('${destination.path}/build/web/index.html').exists()) {
      throw StateError(
        'Flutter web build did not produce build/web/index.html.',
      );
    }
    stdout.writeln(
      'Generated Flutter project passed analyze, tests, and web build.',
    );
  } finally {
    if (await root.exists()) await root.delete(recursive: true);
  }
}
