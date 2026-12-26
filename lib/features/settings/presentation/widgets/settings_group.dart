import 'package:material_ui/material_ui.dart';

import 'package:sshub/features/settings/presentation/widgets/settings_label.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_target.dart';

class SettingsGroup extends StatelessWidget {
  final String? label;
  final Color? labelColor;
  final String? description;
  final List<Widget> children;

  const SettingsGroup({
    super.key,
    this.label,
    this.labelColor,
    this.description,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = this.label;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) SettingsLabel(label, color: labelColor),
        if (description != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              description!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          children[i],
        ],
      ],
    );
    return label == null
        ? content
        : SettingsTarget(title: label, child: content);
  }
}
