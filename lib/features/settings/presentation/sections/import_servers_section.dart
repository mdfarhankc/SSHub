import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/features/settings/presentation/widgets/settings_group.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_row.dart';
import 'package:sshub/features/ssh/presentation/widgets/ssh_config_import_sheet.dart';

class ImportServersSection extends StatelessWidget {
  const ImportServersSection({super.key});

  @override
  Widget build(BuildContext context) => SettingsGroup(
    label: "Servers",
    children: [
      SettingsRow(
        icon: LucideIcons.fileDown,
        title: "Import SSH config",
        subtitle: "Add the servers from your OpenSSH config file.",
        keepInline: true,
        control: OutlinedButton(
          onPressed: () => importSshConfig(context),
          child: const Text("Import"),
        ),
      ),
    ],
  );
}
