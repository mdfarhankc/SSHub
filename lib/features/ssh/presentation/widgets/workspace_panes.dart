import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/features/ssh/presentation/cubit/workspace_session.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_sessions_cubit.dart';

class WorkspacePanes extends StatefulWidget {
  final WorkspaceSessionsState state;
  final bool split;
  final Widget Function(WorkspaceSession session) viewFor;
  final Widget? Function(WorkspaceSession session) headerFor;
  final ValueChanged<WorkspaceSession> onActivate;
  final ValueChanged<WorkspaceSession> onLeaveSplit;

  const WorkspacePanes({
    super.key,
    required this.state,
    required this.split,
    required this.viewFor,
    required this.headerFor,
    required this.onActivate,
    required this.onLeaveSplit,
  });

  static const minSplitWidth = 900.0;

  @override
  State<WorkspacePanes> createState() => _WorkspacePanesState();
}

class _WorkspacePanesState extends State<WorkspacePanes> {
  static const _minShare = 0.25;
  static const _grabWidth = 9.0;

  double _leftShare = 0.5;

  void _resize(double delta, double width) => setState(
    () => _leftShare = (_leftShare + delta / width).clamp(
      _minShare,
      1 - _minShare,
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final state = widget.state;
      final divider = (size.width * _leftShare).roundToDouble();
      final full = Offset.zero & size;
      final left = Rect.fromLTRB(0, 0, divider, size.height);
      final right = Rect.fromLTRB(divider + 1, 0, size.width, size.height);

      Rect rectOf(WorkspaceSession session) {
        if (!widget.split) return full;
        if (session == state.left) return left;
        return session == state.right ? right : full;
      }

      bool isShown(WorkspaceSession session) =>
          session == state.active || (widget.split && session == state.beside);

      return Stack(
        children: [
          for (final session in state.sessions)
            Positioned.fromRect(
              key: ObjectKey(session),
              rect: rectOf(session),
              child: Visibility(
                visible: isShown(session),
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: _pane(session, inSplit: widget.split),
              ),
            ),
          if (widget.split)
            Positioned(
              key: const ValueKey('divider'),
              left: divider - _grabWidth ~/ 2,
              top: 0,
              bottom: 0,
              width: _grabWidth,
              child: _Divider(
                onDrag: (delta) => _resize(delta, size.width),
                onReset: () => setState(() => _leftShare = 0.5),
              ),
            ),
        ],
      );
    },
  );

  Widget _pane(WorkspaceSession session, {required bool inSplit}) {
    final isActive = session == widget.state.active;
    final isShown = isActive || session == widget.state.beside;
    final header = inSplit && isShown ? widget.headerFor(session) : null;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: isActive ? null : (_) => widget.onActivate(session),
      child: ClipRect(
        child: Column(
          children: [
            if (inSplit && isShown)
              _PaneHeader(
                key: const ValueKey('header'),
                session: session,
                isActive: isActive,
                onClose: () => widget.onLeaveSplit(session),
              ),
            if (header != null)
              KeyedSubtree(key: const ValueKey('extra'), child: header),
            Expanded(
              key: const ValueKey('view'),
              child: widget.viewFor(session),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaneHeader extends StatelessWidget {
  final WorkspaceSession session;
  final bool isActive;
  final VoidCallback onClose;

  const _PaneHeader({
    super.key,
    required this.session,
    required this.isActive,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = isActive ? scheme.onSurface : scheme.onSurfaceVariant;
    return Container(
      height: 32,
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: isActive ? scheme.surfaceContainerHigh : scheme.surface,
        border: Border(
          top: BorderSide(
            color: isActive ? scheme.primary : Colors.transparent,
            width: 2,
          ),
          bottom: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Icon(session.icon, size: 14, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              session.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: color,
              ),
            ),
          ),
          IconButton(
            tooltip: "Hide from split view",
            icon: const Icon(LucideIcons.x, size: 14),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            color: scheme.onSurfaceVariant,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatefulWidget {
  final ValueChanged<double> onDrag;
  final VoidCallback onReset;
  const _Divider({required this.onDrag, required this.onReset});

  @override
  State<_Divider> createState() => _DividerState();
}

class _DividerState extends State<_Divider> {
  bool _hovering = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlighted = _hovering || _dragging;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => setState(() => _dragging = true),
        onHorizontalDragUpdate: (d) => widget.onDrag(d.delta.dx),
        onHorizontalDragEnd: (_) => setState(() => _dragging = false),
        onHorizontalDragCancel: () => setState(() => _dragging = false),
        onDoubleTap: widget.onReset,
        child: Center(
          child: Container(
            width: highlighted ? 3 : 1,
            color: highlighted ? scheme.primary : scheme.outlineVariant,
          ),
        ),
      ),
    );
  }
}
