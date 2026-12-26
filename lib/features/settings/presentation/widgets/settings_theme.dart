import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';

// Neutral controls, so the accent only marks selected and switched-on states.
class SettingsTheme extends StatelessWidget {
  final Widget child;
  const SettingsTheme({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.radiusXs),
    );
    const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    return Theme(
      data: theme.copyWith(
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            backgroundColor: scheme.surfaceContainerHigh,
            foregroundColor: scheme.onSurface,
            side: BorderSide(color: scheme.outlineVariant),
            shape: shape,
            padding: padding,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: scheme.onSurface,
            shape: shape,
            padding: padding,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(shape: shape, padding: padding),
        ),
      ),
      child: child,
    );
  }
}
