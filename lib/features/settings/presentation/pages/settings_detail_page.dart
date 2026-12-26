import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/widgets/content_app_bar.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_section.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_target.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_theme.dart';

// The drill-down page shown on a phone after tapping a settings category.
class SettingsDetailPage extends StatelessWidget {
  final SettingsSection section;
  final SettingsJump? jump;
  const SettingsDetailPage({super.key, required this.section, this.jump});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ContentAppBar(section.title),
      body: SafeArea(
        child: SettingsJumpScope(
          jump: jump,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
            child: SettingsTheme(child: Builder(builder: section.body)),
          ),
        ),
      ),
    );
  }
}
