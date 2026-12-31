import 'dart:io';

import 'package:path/path.dart' as p;

import 'flutter_app_template.dart';

typedef FlutterCommandRunner =
    Future<ProcessResult> Function(
      String executable,
      List<String> arguments, {
      String? workingDirectory,
    });

class FlutterProjectOptions {
  const FlutterProjectOptions({
    required this.app,
    required this.destination,
    this.platforms = const {'android', 'ios', 'web'},
    this.runAnalyze = true,
    this.runTests = true,
  });

  final FlutterAppOptions app;
  final Directory destination;
  final Set<String> platforms;
  final bool runAnalyze;
  final bool runTests;
}

class FlutterProjectResult {
  const FlutterProjectResult({
    required this.directory,
    required this.generatedFiles,
    required this.commands,
  });

  final Directory directory;
  final int generatedFiles;
  final List<String> commands;
}

/// Generates a complete Flutter project using the installed Flutter SDK.
class FlutterProjectGenerator {
  FlutterProjectGenerator({
    required this.templateRoot,
    FlutterCommandRunner? commandRunner,
  }) : _commandRunner = commandRunner ?? _runProcess;

  final Directory templateRoot;
  final FlutterCommandRunner _commandRunner;

  static const _supportedPlatforms = {
    'android',
    'ios',
    'web',
    'linux',
    'macos',
    'windows',
  };

  Future<FlutterProjectResult> generate(FlutterProjectOptions options) async {
    _validateOptions(options);
    final destination = Directory(
      p.normalize(p.absolute(options.destination.path)),
    );
    if (await destination.exists()) {
      throw FileSystemException(
        'Refusing to overwrite an existing project directory.',
        destination.path,
      );
    }

    final parent = destination.parent;
    await parent.create(recursive: true);
    final staging = await parent.createTemp(
      '.${p.basename(destination.path)}.anyam-',
    );
    final commands = <String>[];
    var generatedFiles = 0;

    try {
      await _run(
        'flutter',
        [
          'create',
          '--empty',
          '--project-name=${options.app.name}',
          '--platforms=${(options.platforms.toList()..sort()).join(',')}',
          '--no-pub',
          staging.path,
        ],
        workingDirectory: parent.path,
        commands: commands,
      );

      final rendered = FlutterAppTemplate(
        templateRoot: templateRoot,
      ).generate(options.app);
      for (final entry in rendered.entries) {
        final relative = p.normalize(entry.key);
        if (p.isAbsolute(relative) ||
            p.split(relative).any((part) => part == '..')) {
          throw StateError('Generated path escaped the project directory.');
        }
        final output = File(p.join(staging.path, relative));
        await output.parent.create(recursive: true);
        await output.writeAsString(entry.value, flush: true);
        generatedFiles++;
      }

      await _run(
        'dart',
        ['format', '.'],
        workingDirectory: staging.path,
        commands: commands,
      );
      await _run(
        'flutter',
        ['pub', 'get'],
        workingDirectory: staging.path,
        commands: commands,
      );
      if (options.runAnalyze) {
        await _run(
          'flutter',
          ['analyze'],
          workingDirectory: staging.path,
          commands: commands,
        );
      }
      if (options.runTests) {
        await _run(
          'flutter',
          ['test'],
          workingDirectory: staging.path,
          commands: commands,
        );
      }

      if (await destination.exists()) {
        throw FileSystemException(
          'Destination appeared during generation; refusing to overwrite it.',
          destination.path,
        );
      }
      await staging.rename(destination.path);
      return FlutterProjectResult(
        directory: destination,
        generatedFiles: generatedFiles,
        commands: List.unmodifiable(commands),
      );
    } catch (_) {
      if (await staging.exists()) await staging.delete(recursive: true);
      rethrow;
    }
  }

  void _validateOptions(FlutterProjectOptions options) {
    final name = options.app.name;
    if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'Invalid Dart package name.');
    }
    if (options.platforms.isEmpty) {
      throw ArgumentError.value(
        options.platforms,
        'platforms',
        'Select at least one platform.',
      );
    }
    final unsupported =
        options.platforms.difference(_supportedPlatforms).toList()..sort();
    if (unsupported.isNotEmpty) {
      throw ArgumentError.value(
        unsupported,
        'platforms',
        'Unsupported Flutter platforms: ${unsupported.join(', ')}.',
      );
    }
  }

  Future<void> _run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    required List<String> commands,
  }) async {
    final command = '$executable ${arguments.join(' ')}';
    commands.add(command);
    final result = await _commandRunner(
      executable,
      arguments,
      workingDirectory: workingDirectory,
    );
    if (result.exitCode != 0) {
      throw FlutterGenerationException(
        command: command,
        exitCode: result.exitCode,
        stdout: result.stdout.toString(),
        stderr: result.stderr.toString(),
      );
    }
  }

  static Future<ProcessResult> _runProcess(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) => Process.run(executable, arguments, workingDirectory: workingDirectory);
}

class FlutterGenerationException implements Exception {
  const FlutterGenerationException({
    required this.command,
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  final String command;
  final int exitCode;
  final String stdout;
  final String stderr;

  @override
  String toString() => [
    'Flutter project generation failed while running: $command',
    'Exit code: $exitCode',
    if (stdout.isNotEmpty) 'stdout:\n$stdout',
    if (stderr.isNotEmpty) 'stderr:\n$stderr',
  ].join('\n');
}
