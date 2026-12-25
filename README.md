# Anyam

    cd apps/anyam_app
    flutter create . --platforms=web,android && rm test/widget_test.dart
    flutter pub get && flutter test && flutter run -d chrome

- `packages/anyam_core`: IR, registry, compiler, interpreter, extension contract (pure Dart)
- `packages/anyam_codegen`: Mustache targets (pure Dart)
- `packages/anyam_design_system`: tokens, shapes, block widgets
- `packages/anyam_editor`: workspace state and drag and drop
- `extensions/*`: motion, control, math, variables
- `apps/anyam_app`: composes everything
