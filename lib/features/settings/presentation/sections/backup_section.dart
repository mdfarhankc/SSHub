import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/widgets/app_snack_bar.dart';
import 'package:sshub/core/widgets/blurred_bottom_sheet.dart';
import 'package:sshub/features/settings/presentation/cubit/backup_cubit.dart';
import 'package:sshub/features/settings/presentation/widgets/export_options_dialog.dart';
import 'package:sshub/features/settings/presentation/widgets/passphrase_dialog.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_group.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_row.dart';
import 'package:sshub/features/snippets/presentation/bloc/snippet_list_bloc.dart';
import 'package:sshub/features/ssh/presentation/bloc/server_list_bloc.dart';
import 'package:sshub/features/workflows/presentation/bloc/workflow_list_bloc.dart';

class BackupSection extends StatelessWidget {
  const BackupSection({super.key});

  Future<void> _export(BuildContext context) async {
    final options = await showBlurredBottomSheet<ExportOptions>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const ExportOptionsDialog(),
    );
    if (options == null || !context.mounted) return;
    context.read<BackupCubit>().export(options);
  }

  Future<void> _onState(BuildContext context, BackupState state) async {
    switch (state.status) {
      case BackupStatus.working:
        showAppLoadingSnackBar(context, state.message ?? "Working...");
      case BackupStatus.needsPassphrase:
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        final passphrase = await showBlurredBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => const PassphraseDialog(),
        );
        if (!context.mounted) return;
        final cubit = context.read<BackupCubit>();
        if (passphrase == null) {
          cubit.cancelImport();
        } else {
          cubit.submitPassphrase(passphrase);
        }
      case BackupStatus.exported:
        showAppSnackBar(context, "Backup exported");
      case BackupStatus.imported:
        context.read<ServerListBloc>().add(ServerListLoaded());
        context.read<SnippetListBloc>().add(SnippetListLoaded());
        context.read<WorkflowListBloc>().add(WorkflowListLoaded());
        showAppSnackBar(context, "Backup restored");
      case BackupStatus.failure:
        showAppSnackBar(
          context,
          state.message ?? "Something went wrong",
          success: false,
        );
      case BackupStatus.idle:
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BackupCubit, BackupState>(
      listener: _onState,
      child: SettingsGroup(
        label: "Backup",
        children: [
          SettingsRow(
            icon: LucideIcons.upload,
            title: "Export backup",
            subtitle:
                "Save servers, snippets, workflows and settings to a file.",
            keepInline: true,
            control: OutlinedButton(
              onPressed: () => _export(context),
              child: const Text("Export"),
            ),
          ),
          SettingsRow(
            icon: LucideIcons.download,
            title: "Import backup",
            subtitle: "Restore from a file exported by SSHub.",
            keepInline: true,
            control: OutlinedButton(
              onPressed: () => context.read<BackupCubit>().pickAndImport(),
              child: const Text("Import"),
            ),
          ),
        ],
      ),
    );
  }
}
