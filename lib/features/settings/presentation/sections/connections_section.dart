import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_group.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_reset_row.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_row.dart';

class ConnectionsSection extends StatefulWidget {
  const ConnectionsSection({super.key});

  @override
  State<ConnectionsSection> createState() => _ConnectionsSectionState();
}

class _ConnectionsSectionState extends State<ConnectionsSection> {
  late final TextEditingController _port;
  late final TextEditingController _username;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsCubit>().state.settings;
    _port = TextEditingController(text: settings.defaultPort.toString());
    _username = TextEditingController(text: settings.defaultUsername);
  }

  @override
  void dispose() {
    _port.dispose();
    _username.dispose();
    super.dispose();
  }

  InputDecoration _decoration(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      fillColor: scheme.surfaceContainerHigh,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusXs),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusXs),
        borderSide: BorderSide(color: scheme.primary),
      ),
    );
  }

  void _reset(SettingsCubit cubit) {
    cubit.resetConnections();
    final settings = cubit.state.settings;
    _port.text = settings.defaultPort.toString();
    _username.text = settings.defaultUsername;
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SettingsCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          description: "Values prefilled when you add a new server.",
          children: [
            SettingsRow(
              icon: LucideIcons.ethernetPort,
              title: "Default port",
              subtitle: "Usually 22.",
              control: SizedBox(
                width: 100,
                child: TextField(
                  controller: _port,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                  decoration: _decoration(context),
                  onChanged: (v) {
                    final port = int.tryParse(v);
                    if (port != null && port >= 1 && port <= 65535) {
                      cubit.updateDefaultPort(port);
                    }
                  },
                ),
              ),
            ),
            SettingsRow(
              icon: LucideIcons.circleUser,
              title: "Default username",
              subtitle: "Leave blank for none.",
              control: SizedBox(
                width: 180,
                child: TextField(
                  controller: _username,
                  decoration: _decoration(context),
                  onChanged: (v) => cubit.updateDefaultUsername(v.trim()),
                ),
              ),
            ),
          ],
        ),
        SettingsResetRow(onReset: () => _reset(cubit)),
      ],
    );
  }
}
