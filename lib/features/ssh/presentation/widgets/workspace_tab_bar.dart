import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';
import 'package:sshub/core/theme/server_colors.dart';
import 'package:sshub/core/widgets/app_menu.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_session.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_sessions_cubit.dart';
import 'package:sshub/features/ssh/presentation/widgets/open_server_tab.dart';
import 'package:sshub/features/ssh/presentation/widgets/split_view_actions.dart';

class WorkspaceTabBar extends StatelessWidget {
  final VoidCallback onNewTab;
  const WorkspaceTabBar({super.key, required this.onNewTab});

  static const height = 44.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return BlocBuilder<WorkspaceSessionsCubit, WorkspaceSessionsState>(
      builder: (context, state) {
        final sessions = context.read<WorkspaceSessionsCubit>();
        return Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: scheme.outlineVariant),
              bottom: BorderSide(color: scheme.outlineVariant),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                for (var index = 0; index < state.sessions.length; index++) ...[
                  if (index > 0) const SizedBox(width: 6),
                  _Tab(
                    session: state.sessions[index],
                    index: index,
                    selected: index == state.activeIndex,
                    beside:
                        state.sessions[index] == state.beside &&
                        canSplitView(context),
                    onTap: () => sessions.setActive(index),
                    onClose: () =>
                        _closeTab(context, sessions, state.sessions[index]),
                  ),
                ],
                const SizedBox(width: 6),
                IconButton(
                  tooltip: sessions.isFull
                      ? "Tab limit reached"
                      : "New session (Ctrl+Shift+T)",
                  icon: const Icon(LucideIcons.plus, size: 20),
                  onPressed: sessions.isFull ? null : onNewTab,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Opens another session to the same server, matching this tab's kind.
void _duplicate(BuildContext context, WorkspaceSession session) {
  switch (session) {
    case TerminalWorkspaceSession():
    case FileWorkspaceSession():
      openServerTab(
        context,
        session.server,
        session.kind,
        focusExisting: false,
      );
    case FileViewerWorkspaceSession(:final file, :final source):
      context.read<WorkspaceSessionsCubit>().openFileViewer(file, source);
  }
}

// Closing a file viewer with unsaved edits warns first; everything else closes
// straight away.
Future<void> _closeTab(
  BuildContext context,
  WorkspaceSessionsCubit sessions,
  WorkspaceSession session,
) async {
  if (session is FileViewerWorkspaceSession && session.cubit.state.dirty) {
    final discard = await _confirmDiscard(context);
    if (!discard || !context.mounted) return;
  }
  // The dialog may have shifted indices, so look the tab up again.
  final index = sessions.state.sessions.indexOf(session);
  if (index != -1) sessions.closeSession(index);
}

Future<bool> _confirmDiscard(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text("Discard changes?"),
      content: const Text("This file has edits that have not been saved."),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text("Keep editing"),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(dialogContext).colorScheme.error,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text("Discard"),
        ),
      ],
    ),
  );
  return discard ?? false;
}

class _Tab extends StatelessWidget {
  final WorkspaceSession session;
  final int index;
  final bool selected;
  final bool beside;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _Tab({
    required this.session,
    required this.index,
    required this.selected,
    required this.beside,
    required this.onTap,
    required this.onClose,
  });

  // Right-click on desktop, long-press on touch: both land on the same menu.
  Future<void> _showMenu(BuildContext context, Offset globalPos) {
    final sessions = context.read<WorkspaceSessionsCubit>();
    final onlyTab = sessions.state.sessions.length <= 1;
    final isOnScreen = sessions.state.isSplit && (selected || beside);
    return showAppMenu(
      context: context,
      globalPosition: globalPos,
      actions: [
        ContextMenuAction(
          icon: LucideIcons.copyPlus,
          label: "Duplicate",
          onPressed: () => _duplicate(context, session),
        ),
        if (canSplitView(context))
          ContextMenuAction(
            icon: LucideIcons.columns2,
            label: isOnScreen ? "Leave split view" : "Open in split view",
            onPressed: () => isOnScreen
                ? toggleSplitView(context)
                : openInSplitView(context, session),
          ),
        ContextMenuAction(
          icon: LucideIcons.x,
          label: "Close",
          onPressed: () => _closeTab(context, sessions, session),
        ),
        // Meaningless with a single tab, so left out rather than disabled.
        if (!onlyTab)
          ContextMenuAction(
            icon: LucideIcons.listX,
            label: "Close others",
            onPressed: () => sessions.closeOthers(index),
          ),
        ContextMenuAction(
          icon: LucideIcons.xCircle,
          label: "Close all",
          onPressed: sessions.closeAll,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = ServerColors.resolve(session.server.colorValue, scheme);
    final switcher = switch (session) {
      TerminalWorkspaceSession() => (
        icon: LucideIcons.folder,
        tip: "Browse files",
        run: () => openServerTab(context, session.server, WorkspaceKind.files),
      ),
      FileWorkspaceSession() => (
        icon: LucideIcons.terminal,
        tip: "Open terminal",
        run: () =>
            openServerTab(context, session.server, WorkspaceKind.terminal),
      ),
      FileViewerWorkspaceSession() => null,
    };

    return Center(
      child: GestureDetector(
        onSecondaryTapDown: (d) => _showMenu(context, d.globalPosition),
        onLongPressStart: (d) => _showMenu(context, d.globalPosition),
        child: Material(
          color: selected
              ? scheme.surfaceContainerHighest
              : beside
              ? scheme.surfaceContainerHigh
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            child: Container(
              height: 32,
              padding: const EdgeInsets.only(left: 10, right: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                border: Border.all(
                  color: selected
                      ? accent.withValues(alpha: 0.5)
                      : beside
                      ? scheme.outlineVariant
                      : Colors.transparent,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(session.icon, size: 13, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Text(
                      session.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: selected
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: selected
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  if (switcher != null) ...[
                    IconButton(
                      tooltip: switcher.tip,
                      icon: Icon(switcher.icon, size: 14),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 24,
                        minHeight: 24,
                      ),
                      color: scheme.onSurfaceVariant,
                      onPressed: switcher.run,
                    ),
                    VerticalDivider(
                      width: 11,
                      indent: 9,
                      endIndent: 9,
                      color: scheme.outlineVariant,
                    ),
                  ],
                  IconButton(
                    tooltip: "Close (Ctrl+Shift+W)",
                    icon: const Icon(LucideIcons.x, size: 14),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    color: scheme.onSurfaceVariant,
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
