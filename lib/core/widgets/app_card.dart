import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final Color? tint;
  final VoidCallback? onTap;

  const AppCard({super.key, required this.child, this.tint, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = this.tint;
    return Material(
      color: tint == null
          ? scheme.surfaceContainerLow
          : Color.alphaBlend(
              tint.withValues(alpha: 0.18),
              scheme.surfaceContainerLow,
            ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        side: BorderSide(
          color: tint?.withValues(alpha: 0.5) ?? scheme.outlineVariant,
        ),
      ),
      child: onTap == null ? child : InkWell(onTap: onTap, child: child),
    );
  }
}
