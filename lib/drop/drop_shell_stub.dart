// Stub for non-desktop platforms – returns a pass-through widget.
import 'package:flutter/material.dart';

class DropShell extends StatelessWidget {
  final Widget child;
  final Future<void> Function(String filePath)? onFileDropped;

  const DropShell({super.key, required this.child, this.onFileDropped});

  @override
  Widget build(BuildContext context) => child;
}
