import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/widgets/app_card.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_target.dart';

class SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget control;
  // Keep the control on the right at every width (switches, buttons).
  final bool keepInline;
  final bool danger;
  final VoidCallback? onTap;

  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.control,
    this.keepInline = false,
    this.danger = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = Row(
      children: [
        Icon(icon, size: 20, color: danger ? scheme.error : scheme.onSurface),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return SettingsTarget(
      title: title,
      child: AppCard(
        tint: danger ? scheme.error : null,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (!keepInline && constraints.maxWidth < 450) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [text, const SizedBox(height: 12), control],
                );
              }
              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    Expanded(child: text),
                    const SizedBox(width: 16),
                    control,
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
