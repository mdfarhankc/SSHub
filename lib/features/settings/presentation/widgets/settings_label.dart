import 'package:material_ui/material_ui.dart';

// The small heading above a group of settings, e.g. "Theme", "Preferences".
class SettingsLabel extends StatelessWidget {
  final String text;
  final Color? color;

  const SettingsLabel(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          color: color ?? theme.colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
