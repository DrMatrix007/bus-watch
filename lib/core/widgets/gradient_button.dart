import 'package:bus_watch/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class GradientButton extends StatelessWidget {
  const GradientButton({super.key, required this.onPressed, required this.child});

  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: enabled
          ? AppTheme.glowDecoration(borderRadius: 14)
          : BoxDecoration(
              color: Colors.grey.shade800,
              borderRadius: BorderRadius.circular(14),
            ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: enabled ? Colors.black : Colors.white38,
                fontWeight: FontWeight.bold,
              ),
              child: IconTheme.merge(
                data: IconThemeData(color: enabled ? Colors.black : Colors.white38),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
