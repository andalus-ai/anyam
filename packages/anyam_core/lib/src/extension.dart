import 'language.dart';

/// Builds a registry by registering each extension as an atomic contribution.
///
/// If an extension fails validation, no definitions or operations from that
/// extension are committed to the returned registry.
BlockRegistry buildRegistry(List<AnyamExtension> extensions) {
  final registry = BlockRegistry();
  for (final extension in extensions) {
    registry.registerExtension(extension);
  }
  return registry;
}
