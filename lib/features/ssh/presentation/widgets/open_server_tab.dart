import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/widgets/app_snack_bar.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_session.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_sessions_cubit.dart';

// False when the tab limit blocked it, so callers stay where they are.
bool openServerTab(
  BuildContext context,
  SshServer server,
  WorkspaceKind kind, {
  bool focusExisting = true,
}) {
  final sessions = context.read<WorkspaceSessionsCubit>();
  final opened = switch (kind) {
    WorkspaceKind.terminal => sessions.openTerminal(
      server,
      focusExisting: focusExisting,
    ),
    WorkspaceKind.files => sessions.openFiles(
      server,
      focusExisting: focusExisting,
    ),
    WorkspaceKind.fileViewer => true,
  };
  if (!opened) showTabLimitReached(context);
  return opened;
}

void showTabLimitReached(BuildContext context) => showAppSnackBar(
  context,
  "All ${WorkspaceSessionsCubit.maxSessions} tabs are in use. "
  "Close one to open another.",
  success: false,
);
