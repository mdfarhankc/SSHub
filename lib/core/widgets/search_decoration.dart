import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';

InputDecoration searchDecoration(
  BuildContext context, {
  required String hint,
  VoidCallback? onClear,
}) {
  final scheme = Theme.of(context).colorScheme;
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppTheme.radiusXs),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    hintText: hint,
    fillColor: scheme.surfaceContainerLow,
    contentPadding: const EdgeInsets.symmetric(vertical: 11),
    enabledBorder: border(scheme.outlineVariant),
    focusedBorder: border(scheme.primary),
    prefixIcon: const Icon(LucideIcons.search, size: 18),
    suffixIcon: onClear == null
        ? null
        : IconButton(
            tooltip: "Clear",
            icon: const Icon(LucideIcons.x, size: 16),
            onPressed: onClear,
          ),
  );
}
