import 'package:material_ui/material_ui.dart';
import 'workspace.dart';

/// Asks for a name and saves the workspace under it.
Future<void> showSaveProject(BuildContext context, Workspace ws) async {
  final names = await ws.projectNames();
  if (!context.mounted) return;
  var name = ws.projectName ?? 'My project';
  final chosen = await showDialog<String>(
    context: context,
    builder:
        (context) => StatefulBuilder(
          builder: (context, setState) {
            final trimmed = name.trim();
            final replaces =
                names.contains(trimmed) && trimmed != ws.projectName;
            return AlertDialog(
              title: const Text('Save project'),
              content: TextFormField(
                initialValue: name,
                autofocus: true,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'Name'),
                onChanged: (v) => setState(() => name = v),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed:
                      trimmed.isEmpty
                          ? null
                          : () => Navigator.pop(context, trimmed),
                  child: Text(replaces ? 'Replace' : 'Save'),
                ),
              ],
            );
          },
        ),
  );
  if (chosen != null) await ws.saveAs(chosen);
}

/// Lists saved projects to open or delete.
Future<void> showOpenProject(BuildContext context, Workspace ws) async {
  final names = await ws.projectNames();
  if (!context.mounted) return;
  final chosen = await showDialog<String>(
    context: context,
    builder:
        (context) => StatefulBuilder(
          builder:
              (context, setState) => SimpleDialog(
                title: const Text('Open project'),
                children: [
                  if (names.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Nothing saved yet.'),
                    ),
                  for (final name in names)
                    ListTile(
                      title: Text(name),
                      onTap: () => Navigator.pop(context, name),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Delete $name',
                        onPressed: () async {
                          if (!await _confirmDelete(context, name)) return;
                          await ws.deleteProject(name);
                          if (context.mounted)
                            setState(() => names.remove(name));
                        },
                      ),
                    ),
                ],
              ),
        ),
  );
  if (chosen != null) await ws.openProject(chosen);
}

Future<bool> _confirmDelete(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Delete "$name"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
    ) ??
    false;
