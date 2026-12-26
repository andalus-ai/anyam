import 'package:anyam_core/anyam_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anyam_design_system/anyam_design_system.dart';
import 'package:anyam_editor/anyam_editor.dart';
import 'extensions.dart';
import 'home_page.dart';

void main() => runApp(AnyamApp(appRegistry()));

class AnyamApp extends StatelessWidget {
  const AnyamApp(this.registry, {super.key});
  final BlockRegistry registry;
  @override
  Widget build(BuildContext context) => ProviderScope(
        overrides: [workspace.overrideWith((_) => Workspace(registry)..restoreProgress())],
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: anyamTheme,
            home: const HomePage()),
      );
}
