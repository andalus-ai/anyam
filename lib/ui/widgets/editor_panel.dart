import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/workspace.dart';
import '../painters.dart';
import 'block_list.dart';

class EditorPanel extends ConsumerWidget {
  const EditorPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspace);
    return CustomPaint(
      painter: Weave(),
      child: SizedBox.expand(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('When start is pressed'),
                  BlockList(ws.blocks),
                ]),
          ),
        ),
      ),
    );
  }
}
