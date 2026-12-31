import 'package:material_ui/material_ui.dart';
import 'tokens.dart';

/// Monospace source with some lines highlighted.
class CodeView extends StatelessWidget {
  const CodeView(this.code, {super.key, this.highlighted = const {}});
  final String code;
  final Set<int> highlighted;

  @override
  Widget build(BuildContext context) {
    final lines = code.split('\n');
    return SelectableText.rich(
      TextSpan(
        children: [
          for (var i = 0; i < lines.length; i++)
            TextSpan(
              text: '${lines[i]}\n',
              style:
                  highlighted.contains(i)
                      ? const TextStyle(backgroundColor: snap)
                      : null,
            ),
        ],
      ),
      style: const TextStyle(fontFamily: 'monospace'),
    );
  }
}
