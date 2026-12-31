import 'package:anyam_core/anyam_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('connector compatibility', () {
    const statementOutput = ConnectorSpec(
      ConnectorKind.statement,
      ConnectorDirection.output,
    );
    const reporterOutput = ConnectorSpec(
      ConnectorKind.reporter,
      ConnectorDirection.output,
    );
    const booleanOutput = ConnectorSpec(
      ConnectorKind.boolean,
      ConnectorDirection.output,
    );
    const reporterInput = ConnectorSpec(
      ConnectorKind.reporter,
      ConnectorDirection.input,
    );
    const booleanInput = ConnectorSpec(
      ConnectorKind.boolean,
      ConnectorDirection.input,
    );
    const statementInput = ConnectorSpec(
      ConnectorKind.statement,
      ConnectorDirection.input,
    );

    test('accepts matching output and input kinds', () {
      expect(ConnectorRules.canConnect(reporterOutput, reporterInput), isTrue);
      expect(ConnectorRules.canConnect(booleanOutput, booleanInput), isTrue);
      expect(
        ConnectorRules.canConnect(statementOutput, statementInput),
        isTrue,
      );
    });

    test('rejects mismatched kinds and reversed directions', () {
      expect(ConnectorRules.canConnect(reporterOutput, booleanInput), isFalse);
      expect(ConnectorRules.canConnect(booleanOutput, reporterInput), isFalse);
      expect(ConnectorRules.canConnect(reporterInput, reporterOutput), isFalse);
      expect(
        ConnectorRules.canConnect(statementInput, statementOutput),
        isFalse,
      );
    });
  });
}
