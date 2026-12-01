import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'theme.dart';

/// Glass card: radius 14, blur 16, surface at 82%, 1px line border.
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius radius;
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = const BorderRadius.all(Radius.circular(14)),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: C.surface.withValues(alpha: 0.82),
            borderRadius: radius,
            border: Border.all(color: C.line),
          ),
          child: child,
        ),
      ),
    );
  }
}
