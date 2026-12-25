import 'package:flutter/material.dart';
import '../../core/language.dart';
import '../../state/workspace.dart';

/// An input hole that only accepts one kind of value block.
class Socket extends StatelessWidget {
  const Socket(
      {super.key,
      required this.kind,
      required this.onDrop,
      required this.child});
  final String kind;
  final ValueChanged<Block> onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) => DragTarget<Block>(
        onWillAcceptWithDetails: (d) => registry[d.data.type].kind == kind,
        onAcceptWithDetails: (d) => onDrop(d.data),
        builder: (_, over, __) => Container(
          margin: const EdgeInsets.only(right: 6),
          foregroundDecoration: over.isEmpty
              ? null
              : BoxDecoration(
                  border: Border.all(color: const Color(0xFFFFC53D), width: 3)),
          child: child,
        ),
      );
}
