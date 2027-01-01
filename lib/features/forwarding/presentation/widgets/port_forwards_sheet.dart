import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_colors.dart';
import 'package:sshub/core/theme/app_theme.dart';
import 'package:sshub/core/widgets/blurred_bottom_sheet.dart';
import 'package:sshub/features/forwarding/presentation/cubit/port_forward_cubit.dart';
import 'package:sshub/features/forwarding/presentation/widgets/port_forward_dialog.dart';
import 'package:sshub/features/ssh/domain/entities/port_forward.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/presentation/bloc/server_list_bloc.dart';

class PortForwardsSheet extends StatelessWidget {
  final String serverId;
  const PortForwardsSheet({super.key, required this.serverId});

  static Future<void> show(BuildContext context, SshServer server) =>
      showBlurredBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => PortForwardsSheet(serverId: server.id),
      );

  Future<void> _edit(BuildContext context, [PortForward? forward]) async {
    final saved = await PortForwardDialog.show(context, forward: forward);
    if (saved == null || !context.mounted) return;
    _save(
      context,
      (forwards) => forward == null
          ? [...forwards, saved]
          : [for (final f in forwards) f.id == saved.id ? saved : f],
    );
  }

  void _delete(BuildContext context, PortForward forward) => _save(
    context,
    (forwards) => forwards.where((f) => f.id != forward.id).toList(),
  );

  void _save(
    BuildContext context,
    List<PortForward> Function(List<PortForward> forwards) change,
  ) {
    final bloc = context.read<ServerListBloc>();
    final server = _find(bloc.state);
    if (server == null) return;
    bloc.add(ServerUpdated(server.copyWith(forwards: change(server.forwards))));
  }

  SshServer? _find(ServerListState state) =>
      state.servers.where((s) => s.id == serverId).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final server = context.select((ServerListBloc b) => _find(b.state));
    if (server == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.cable, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Port forwarding",
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      server.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _edit(context),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: const Text("Add"),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (server.forwards.isEmpty)
            const _Empty()
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: server.forwards.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final forward = server.forwards[index];
                  return _ForwardTile(
                    key: ValueKey(forward.id),
                    server: server,
                    forward: forward,
                    onEdit: () => _edit(context, forward),
                    onDelete: () => _delete(context, forward),
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
          Text(
            "Only this device can use these ports, and only while SSHub is "
            "open.",
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Column(
          children: [
            Icon(LucideIcons.cable, size: 40, color: color),
            const SizedBox(height: 12),
            Text("No ports yet", style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              "Add one to open the server's database or web app from programs "
              "on this device, such as pgAdmin or your browser.",
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForwardTile extends StatelessWidget {
  final SshServer server;
  final PortForward forward;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ForwardTile({
    super.key,
    required this.server,
    required this.forward,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.select(
      (PortForwardCubit c) => c.state.statuses[forward.id],
    );
    final phase = status?.phase ?? PortForwardPhase.off;
    final message = status?.message;
    final (Color color, String? label) = switch (phase) {
      PortForwardPhase.off => (scheme.error, message),
      PortForwardPhase.starting => (AppColors.of(context).warning, "Starting"),
      PortForwardPhase.reconnecting => (
        AppColors.of(context).warning,
        "Connection dropped, reconnecting",
      ),
      PortForwardPhase.on =>
        message == null
            ? (scheme.primary, "On")
            : (scheme.error, "Last attempt failed: $message"),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  forward.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: "Copy ${forward.localAddress}",
                visualDensity: VisualDensity.compact,
                icon: const Icon(LucideIcons.copy, size: 18),
                onPressed: () => Clipboard.setData(
                  ClipboardData(text: forward.localAddress),
                ),
              ),
              IconButton(
                tooltip: "Edit",
                visualDensity: VisualDensity.compact,
                icon: const Icon(LucideIcons.pencil, size: 18),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: "Delete",
                visualDensity: VisualDensity.compact,
                icon: const Icon(LucideIcons.trash2, size: 18),
                onPressed: onDelete,
              ),
              const SizedBox(width: 4),
              Switch(
                value: phase != PortForwardPhase.off,
                onChanged: (_) =>
                    context.read<PortForwardCubit>().toggle(server, forward),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(forward.localAddress, style: _mono(theme, scheme.onSurface)),
              Icon(
                LucideIcons.arrowRight,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              Text(
                "${forward.remoteAddress} on the server",
                style: _mono(theme, scheme.onSurfaceVariant),
              ),
            ],
          ),
          if (label != null) ...[
            const SizedBox(height: 6),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ],
        ],
      ),
    );
  }

  TextStyle? _mono(ThemeData theme, Color color) => theme.textTheme.bodySmall
      ?.copyWith(color: color, fontFamily: AppTheme.mono);
}
