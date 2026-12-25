import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'extensions.dart';
import 'home_page.dart';

void main() {
  final registry = appRegistry();
  runApp(ProviderScope(
    overrides: [workspace.overrideWith((_) => Workspace(registry))],
    child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: anyamTheme,
        home: const HomePage()),
  ));
}
