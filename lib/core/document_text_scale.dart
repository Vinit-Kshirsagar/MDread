import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class IncreaseTextSizeIntent extends Intent {
  const IncreaseTextSizeIntent();
}

class DecreaseTextSizeIntent extends Intent {
  const DecreaseTextSizeIntent();
}

class ResetTextSizeIntent extends Intent {
  const ResetTextSizeIntent();
}

/// Key equivalents that are not already claimed by the macOS View menu.
/// The menu owns Command-=, Command-Minus, and Command-0.
const textScaleShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.equal, meta: true, shift: true):
      IncreaseTextSizeIntent(),
  SingleActivator(LogicalKeyboardKey.numpadAdd, meta: true):
      IncreaseTextSizeIntent(),
  SingleActivator(LogicalKeyboardKey.numpadSubtract, meta: true):
      DecreaseTextSizeIntent(),
  SingleActivator(LogicalKeyboardKey.numpad0, meta: true):
      ResetTextSizeIntent(),
};

/// Body-text sizes as a percentage of the default. 100 is the designed size.
const textScaleSteps = <int>[80, 90, 100, 110, 125, 150, 175, 200];

/// Document text size for the editor and preview. Chrome (sidebar, toolbars)
/// stays at its normal size.
class DocumentTextScale extends InheritedWidget {
  final int percent;
  final VoidCallback increase;
  final VoidCallback decrease;
  final VoidCallback reset;
  final ValueChanged<int> select;

  const DocumentTextScale({
    super.key,
    required this.percent,
    required this.increase,
    required this.decrease,
    required this.reset,
    required this.select,
    required super.child,
  });

  double get scale => percent / 100.0;

  static DocumentTextScale? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<DocumentTextScale>();
  }

  static double scaleOf(BuildContext context) => maybeOf(context)?.scale ?? 1;

  @override
  bool updateShouldNotify(DocumentTextScale oldWidget) =>
      percent != oldWidget.percent;
}
