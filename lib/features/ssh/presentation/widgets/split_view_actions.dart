import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/widgets/app_snack_bar.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_session.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_sessions_cubit.dart';
import 'package:sshub/features/ssh/presentation/widgets/open_server_tab.dart';
import 'package:sshub/features/ssh/presentation/widgets/server_picker_sheet.dart';
import 'package:sshub/features/ssh/presentation/widgets/workspace_panes.dart';

bool canSplitView(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= WorkspacePanes.minSplitWidth;

void toggleSplitView(BuildContext context) {
  final sessions = context.read<WorkspaceSessionsCubit>();
  final state = sessions.state;
  final active = state.active;
  if (active == null) return;
  if (state.isSplit) {
    sessions.unsplit(active);
    return;
  }
  if (!canSplitView(context)) {
    showAppSnackBar(
      context,
      "Make the window wider to use split view.",
      success: false,
    );
    return;
  }
  if (state.sessions.length > 1) {
    final isLast = state.activeIndex == state.sessions.length - 1;
    final other = state.sessions[state.activeIndex + (isLast ? -1 : 1)];
    sessions.split(active, other, focus: active);
    return;
  }
  ServerPickerSheet.show(
    context,
    onSelected: (server, kind) {
      if (!openServerTab(context, server, kind, focusExisting: false)) return;
      final opened = sessions.state.active;
      if (opened != null) sessions.split(active, opened, focus: opened);
    },
  );
}

void openInSplitView(BuildContext context, WorkspaceSession session) {
  final sessions = context.read<WorkspaceSessionsCubit>();
  final active = sessions.state.active;
  if (active == null || active == session) return toggleSplitView(context);
  sessions.split(active, session, focus: session);
}
