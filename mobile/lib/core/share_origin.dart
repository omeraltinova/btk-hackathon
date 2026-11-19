import 'package:flutter/material.dart';

/// Visible global bounds for a native share popover on iPad.
Rect shareOrigin(BuildContext context) {
  final screen = Offset.zero & MediaQuery.sizeOf(context);
  final object = context.findRenderObject();
  if (object is RenderBox && object.attached && object.hasSize) {
    final bounds = object.localToGlobal(Offset.zero) & object.size;
    final visible = bounds.intersect(screen);
    if (!visible.isEmpty) return visible;
  }
  return Rect.fromLTWH(screen.center.dx, screen.center.dy, 1, 1);
}
