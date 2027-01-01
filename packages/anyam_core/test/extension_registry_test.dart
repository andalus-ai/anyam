import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _Extension implements AnyamExtension {
  _Extension(this.id, {this.blockType = 'sample', this.operationName});

  @override
  final String id;
  final String blockType;
  final String? operationName;

  @override
  void register(BlockRegistry registry) {
    registry.register(
      BlockDef(
        blockType,
        blockType,
        'stack',
        0,
        const {},
        (block, scope) => Move(block.id, NumLit(1)),
      ),
    );
    if (operationName != null) {
      registry.registerOperation(
        operationName!,
        Op((_, __) {}, const {'Python': 'pass'}),
      );
    }
  }
}

class _FailingExtension implements AnyamExtension {
  @override
  String get id => 'org.example.failing';

  @override
  void register(BlockRegistry registry) {
    registry.register(
      BlockDef(
        'fresh',
        'Fresh',
        'stack',
        0,
        const {},
        (block, scope) => Move(block.id, NumLit(1)),
      ),
    );
    registry.registerOperation(
      'already-used',
      Op((_, __) {}, const {'Python': 'pass'}),
    );
  }
}

void main() {
  group('extension registration', () {
    test('records stable extension IDs and contributions', () {
      final registry = buildRegistry([
        _Extension('org.example.motion', operationName: 'pulse'),
      ]);

      expect(registry.extensionIds, ['org.example.motion']);
      expect(registry.all.map((definition) => definition.type), ['sample']);
      expect(registry.ops.keys, contains('pulse'));
    });

    test('rejects malformed extension IDs', () {
      expect(() => buildRegistry([_Extension('Motion')]), throwsArgumentError);
      expect(
        () => buildRegistry([_Extension('org.example.')]),
        throwsArgumentError,
      );
    });

    test('rejects duplicate extension IDs', () {
      expect(
        () => buildRegistry([
          _Extension('org.example.motion', blockType: 'first'),
          _Extension('org.example.motion', blockType: 'second'),
        ]),
        throwsStateError,
      );
    });

    test('rejects duplicate block types across extensions', () {
      expect(
        () => buildRegistry([
          _Extension('org.example.first'),
          _Extension('org.example.second'),
        ]),
        throwsStateError,
      );
    });

    test('rejects duplicate operation names instead of replacing them', () {
      expect(
        () => buildRegistry([
          _Extension(
            'org.example.first',
            blockType: 'first',
            operationName: 'pulse',
          ),
          _Extension(
            'org.example.second',
            blockType: 'second',
            operationName: 'pulse',
          ),
        ]),
        throwsStateError,
      );
    });

    test('does not commit any contribution when registration fails', () {
      final registry =
          BlockRegistry()..registerOperation(
            'already-used',
            Op((_, __) {}, const {'Python': 'pass'}),
          );

      expect(
        () => registry.registerExtension(_FailingExtension()),
        throwsStateError,
      );
      expect(registry.extensionIds, isEmpty);
      expect(() => registry['fresh'], throwsA(isA<CompileError>()));
      expect(registry.ops.keys, ['already-used']);
    });

    test('rejects duplicate operation writes within one extension', () {
      expect(
        () => buildRegistry([_DuplicateOperationExtension()]),
        throwsStateError,
      );
    });

    test('legacy operations default to unknown checkpoint effects', () {
      final operation = Op((_, __) {}, const {'Python': 'pulse()'});

      expect(operation.effect, OpEffect.unknown);
      expect(operation.deterministic, isFalse);
      expect(operation.semanticVersion, isNull);
      expect(operation.checkpointCompatible, isFalse);
    });

    test(
      'explicit pure deterministic versioned operations are checkpoint-safe',
      () {
        final operation = Op(
          (_, __) {},
          const {'Python': 'pulse()'},
          semanticVersion: '1.2.0',
          effect: OpEffect.pure,
          deterministic: true,
        );

        expect(operation.checkpointCompatible, isTrue);
      },
    );
  });
}

class _DuplicateOperationExtension implements AnyamExtension {
  @override
  String get id => 'org.example.duplicate-ops';

  @override
  void register(BlockRegistry registry) {
    registry.registerOperation(
      'pulse',
      Op((_, __) {}, const {'Python': 'pulse()'}),
    );
    registry.registerOperation(
      'pulse',
      Op((_, __) {}, const {'Python': 'other()'}),
    );
  }
}
