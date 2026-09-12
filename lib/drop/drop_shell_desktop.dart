// Desktop implementation – wraps child in a DropTarget from desktop_drop.
// Although compiled on all dart:io platforms (including Android), we guard
// the DropTarget activation with a runtime Platform check.
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:desktop_drop/desktop_drop.dart';

class DropShell extends StatefulWidget {
  final Widget child;
  final Future<void> Function(String filePath)? onFileDropped;

  const DropShell({super.key, required this.child, this.onFileDropped});

  @override
  State<DropShell> createState() => _DropShellState();
}

class _DropShellState extends State<DropShell> {
  bool _isDragging = false;

  /// True when running on a physical desktop OS.
  bool get _isDesktop =>
      !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

  @override
  Widget build(BuildContext context) {
    // On mobile (Android/iOS) skip drag-drop entirely.
    if (!_isDesktop) return widget.child;

    return DropTarget(
      onDragDone: (detail) async {
        if (widget.onFileDropped == null) return;
        if (detail.files.isNotEmpty) {
          final file = detail.files.first;
          if (file.name.endsWith('.md') || file.name.endsWith('.markdown')) {
            await widget.onFileDropped!(file.path);
          }
        }
      },
      onDragEntered: (_) => setState(() => _isDragging = true),
      onDragExited: (_) => setState(() => _isDragging = false),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: _isDragging
                ? Theme.of(context).colorScheme.primary
                : Colors.transparent,
            width: _isDragging ? 4.0 : 0.0,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}
