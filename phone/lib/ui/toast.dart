import 'package:material_ui/material_ui.dart';
import 'theme.dart';

final GlobalKey<ScaffoldMessengerState> messengerKey =
    GlobalKey<ScaffoldMessengerState>();

SnackBar _bar(String text, {String? action, VoidCallback? onAction, int secs = 3}) =>
    SnackBar(
      content: Text(text, style: bodyStyle(size: 14)),
      backgroundColor: C.surface,
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: secs),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: C.line),
      ),
      action: action == null
          ? null
          : SnackBarAction(
              label: action, textColor: C.accent, onPressed: onAction ?? () {}),
    );

void toast(String text) {
  final m = messengerKey.currentState;
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(_bar(text));
}

/// 5 s undo bar: `Deleted` / `Undo`.
void undoBar(VoidCallback onUndo, {String text = 'Deleted'}) {
  final m = messengerKey.currentState;
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(_bar(text, action: 'Undo', onAction: onUndo, secs: 5));
}
