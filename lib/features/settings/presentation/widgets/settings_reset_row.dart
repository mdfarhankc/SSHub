import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/features/settings/presentation/widgets/settings_row.dart';

class SettingsResetRow extends StatelessWidget {
  final String subtitle;
  final VoidCallback? onReset;
  const SettingsResetRow({
    super.key,
    this.subtitle = "Settings on other pages stay as they are.",
    required this.onReset,
  });

  Future<void> _confirm(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Reset this page?"),
        content: const Text(
          "Every setting on this page goes back to its default.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Reset"),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) onReset?.call();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: SettingsRow(
      icon: LucideIcons.rotateCcw,
      title: "Reset this page to default",
      subtitle: subtitle,
      keepInline: true,
      control: OutlinedButton(
        onPressed: onReset == null ? null : () => _confirm(context),
        child: const Text("Reset"),
      ),
    ),
  );
}
