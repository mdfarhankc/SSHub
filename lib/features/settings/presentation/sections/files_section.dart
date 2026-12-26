import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/widgets/app_snack_bar.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_dropdown.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_group.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_reset_row.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_row.dart';

class FilesSection extends StatelessWidget {
  const FilesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state.settings;
    final cubit = context.read<SettingsCubit>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          label: "Downloads",
          description: "Where files and folders from the browser are saved.",
          children: [
            SettingsRow(
              icon: LucideIcons.folderDown,
              title: "Download folder",
              subtitle:
                  settings.downloadDirectory ??
                  "Using the system downloads folder.",
              control: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (settings.downloadDirectory != null) ...[
                    TextButton(
                      onPressed: () => cubit.updateDownloadDirectory(null),
                      child: const Text("Use default"),
                    ),
                    const SizedBox(width: 8),
                  ],
                  OutlinedButton(
                    onPressed: () => _choose(context, cubit),
                    child: const Text("Change"),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        SettingsGroup(
          label: "Browser defaults",
          description: "How the file browser opens for a new server.",
          children: [
            SettingsRow(
              icon: LucideIcons.lock,
              title: "Read-only by default",
              subtitle: "Block changes until you unlock a server's browser.",
              keepInline: true,
              control: Switch(
                value: settings.sftpReadOnly,
                onChanged: cubit.updateSftpReadOnly,
              ),
            ),
            SettingsRow(
              icon: LucideIcons.eye,
              title: "Show hidden files",
              subtitle: "Reveal dotfiles in the listing.",
              keepInline: true,
              control: Switch(
                value: settings.sftpShowHidden,
                onChanged: cubit.updateSftpShowHidden,
              ),
            ),
            SettingsRow(
              icon: LucideIcons.layoutGrid,
              title: "Grid view",
              subtitle: "Open the browser as a grid instead of a list.",
              keepInline: true,
              control: Switch(
                value: settings.sftpGridView,
                onChanged: cubit.updateSftpGridView,
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        SettingsGroup(
          label: "File viewer",
          description:
              "The viewer loads the whole file into memory, so a larger limit "
              "uses more memory and can feel slow to open. Files past the limit "
              "show a preview of the start; download a file to open all of it.",
          children: [
            SettingsRow(
              icon: LucideIcons.fileText,
              title: "Maximum file size",
              subtitle: "Bigger files open as a truncated preview.",
              keepInline: true,
              control: SettingsDropdown<int>(
                value: settings.fileViewerMaxMb,
                width: 120,
                options: [
                  for (final mb in ({
                    1,
                    2,
                    5,
                    10,
                    20,
                    settings.fileViewerMaxMb,
                  }.toList()..sort()))
                    (mb, "$mb MB"),
                ],
                onChanged: cubit.updateFileViewerMaxMb,
              ),
            ),
          ],
        ),
        SettingsResetRow(onReset: cubit.resetFiles),
      ],
    );
  }

  Future<void> _choose(BuildContext context, SettingsCubit cubit) async {
    final picked = await FilePicker.getDirectoryPath(
      dialogTitle: "Choose a download folder",
    );
    if (picked == null) return;
    final writable = await _isWritable(picked);
    if (!context.mounted) return;
    if (!writable) {
      showAppSnackBar(
        context,
        "SSHub cannot save to that folder. Try one inside your own storage.",
        success: false,
      );
      return;
    }
    cubit.updateDownloadDirectory(picked);
  }

  // Scoped storage rejects writes outside app dirs, so probe first.
  static Future<bool> _isWritable(String path) async {
    try {
      final probe = File("$path/.sshub_write_check");
      await probe.writeAsString("");
      await probe.delete();
      return true;
    } catch (_) {
      return false;
    }
  }
}
