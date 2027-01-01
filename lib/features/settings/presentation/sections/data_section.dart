import 'package:material_ui/material_ui.dart';

import 'package:sshub/features/settings/presentation/sections/backup_section.dart';
import 'package:sshub/features/settings/presentation/sections/danger_zone_section.dart';
import 'package:sshub/features/settings/presentation/sections/import_servers_section.dart';

class DataSection extends StatelessWidget {
  const DataSection({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BackupSection(),
      SizedBox(height: 28),
      ImportServersSection(),
      SizedBox(height: 28),
      DangerZoneSection(),
    ],
  );
}
