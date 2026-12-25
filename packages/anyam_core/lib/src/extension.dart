import 'language.dart';

/// Implement this to add blocks without touching the editor.
abstract interface class AnyamExtension {
  void register(BlockRegistry r);
}

BlockRegistry buildRegistry(List<AnyamExtension> extensions) {
  final r = BlockRegistry();
  for (final e in extensions) {
    e.register(r);
  }
  return r;
}
