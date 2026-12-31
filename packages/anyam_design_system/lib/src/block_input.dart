import 'package:material_ui/material_ui.dart';

/// Text field, or dropdown when [options] is given.
class BlockInput extends StatelessWidget {
  const BlockInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.options,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final List<String>? options;

  @override
  Widget build(BuildContext context) => Container(
    width: 60,
    margin: const EdgeInsets.only(right: 6),
    color: Colors.white,
    alignment: Alignment.center,
    child:
        options == null
            ? TextFormField(
              initialValue: value,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(isDense: true),
              onChanged: onChanged,
            )
            : DropdownButton<String>(
              value: value,
              isDense: true,
              items: [
                for (final o in options!)
                  DropdownMenuItem(value: o, child: Text(o)),
              ],
              onChanged: (v) => onChanged(v!),
            ),
  );
}
