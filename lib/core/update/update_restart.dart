import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/update/update_cubit.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_session.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_sessions_cubit.dart';

Future<void> restartToUpdate(BuildContext context) async {
  final update = context.read<UpdateCubit>();
  final sessions = context.read<WorkspaceSessionsCubit>().state.sessions;
  if (sessions.isNotEmpty) {
    final unsaved = sessions.any(
      (s) => s is FileViewerWorkspaceSession && s.cubit.state.dirty,
    );
    final count = sessions.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Restart to update?"),
        content: Text(
          "This closes $count open ${count == 1 ? 'tab' : 'tabs'} and stops "
          "anything running in ${count == 1 ? 'it' : 'them'}."
          "${unsaved ? ' Unsaved file edits will be lost.' : ''}",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Restart"),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
  }
  await update.install();
}
