import 'package:desktop_drop/desktop_drop.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';
import 'package:sshub/features/sftp/presentation/cubit/sftp_cubit.dart';
import 'package:sshub/features/sftp/presentation/widgets/overwrite_confirm_dialog.dart';

class UploadDropZone extends StatefulWidget {
  final SftpCubit cubit;
  final SftpState state;
  final Widget child;

  const UploadDropZone({
    super.key,
    required this.cubit,
    required this.state,
    required this.child,
  });

  @override
  State<UploadDropZone> createState() => _UploadDropZoneState();
}

class _UploadDropZoneState extends State<UploadDropZone> {
  bool _over = false;
  bool _enabled = false;

  void _setOver(bool over) {
    // Disabling the target reports an exit during build.
    if (!_enabled) {
      _over = false;
    } else if (_over != over) {
      setState(() => _over = over);
    }
  }

  void _drop(DropDoneDetails details) => widget.cubit.uploadPaths(
    [
      for (final file in details.files)
        if (file.path.isNotEmpty) file.path,
    ],
    confirmOverwrite: (names) async =>
        mounted && await confirmOverwrite(context, names),
  );

  @override
  Widget build(BuildContext context) {
    // Drops also reach targets behind other tabs and dialogs.
    _enabled =
        Visibility.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    return DropTarget(
      enable: _enabled,
      onDragEntered: (_) => _setOver(true),
      onDragExited: (_) => _setOver(false),
      onDragDone: _drop,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_over && _enabled) _DropHint(state: widget.state),
        ],
      ),
    );
  }
}

class _DropHint extends StatelessWidget {
  final SftpState state;
  const _DropHint({required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = state.readOnly ? scheme.error : scheme.primary;
    return IgnorePointer(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: color, width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              state.readOnly ? LucideIcons.lock : LucideIcons.upload,
              size: 40,
              color: color,
            ),
            const SizedBox(height: 16),
            Text(
              state.readOnly ? "Read-only mode is on" : "Drop to upload",
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              state.readOnly ? "Turn it off to upload here." : state.path,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
