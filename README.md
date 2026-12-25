# Anyam

    flutter create . --platforms=web,android
    rm test/widget_test.dart   # template test that does not apply
    flutter pub get
    flutter test
    flutter run -d chrome

Drag blocks from the left (or tap to append). Drop one on the palette to delete it.
Inputs take a number or a variable name.

- `lib/core/`: IR, block model, extensions, interpreter, code generators (pure Dart)
- `lib/state/`: workspace, history, saving (Riverpod)
- `lib/ui/`: shapes, painters, reusable widgets
