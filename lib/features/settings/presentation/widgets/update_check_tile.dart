import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sshub/core/update/update_cubit.dart';
import 'package:sshub/core/update/update_restart.dart';
import 'package:sshub/core/update/update_service.dart';
import 'package:sshub/core/widgets/app_card.dart';
import 'package:sshub/core/widgets/app_snack_bar.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_target.dart';
import 'package:sshub/features/settings/presentation/widgets/update_sweep.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateCheckTile extends StatelessWidget {
  const UpdateCheckTile({super.key});

  Future<void> _download(BuildContext context, UpdateInfo info) async {
    final cubit = context.read<UpdateCubit>();
    if (cubit.canInstall && info.installer != null) {
      await cubit.download();
      return;
    }
    final opened = await launchUrl(
      Uri.parse(info.url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      showAppSnackBar(context, "Could not open link", success: false);
    }
  }

  void _showNotes(BuildContext context, UpdateInfo info) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text("What's new in ${info.latestVersion}"),
        content: SizedBox(
          width: 400,
          child: _ReleaseNotesView(notes: info.notes),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  IconData _icon(UpdateState state) => switch (state) {
    UpdateIdle() || UpdateChecking() => LucideIcons.refreshCw,
    UpdateLatest() || UpdateReady() => LucideIcons.circleCheck,
    UpdateFailed() => LucideIcons.circleAlert,
    UpdateAvailable() || UpdateDownloading() => LucideIcons.download,
  };

  String _status(UpdateState state) => switch (state) {
    UpdateIdle() => "Updates come from GitHub.",
    UpdateChecking() => "Checking...",
    UpdateLatest(:final version) => "You have the latest version: $version",
    UpdateFailed(:final message) => message,
    UpdateAvailable(:final info, :final error) =>
      error ?? "New version available: ${info.latestVersion}",
    UpdateDownloading(:final info, :final progress) =>
      "Downloading: ${info.latestVersion} · ${(progress * 100).floor()}%",
    UpdateReady(:final info, :final error) =>
      error ?? "Downloaded: ${info.latestVersion}. Restart to install it.",
  };

  List<Widget> _actions(BuildContext context, UpdateState state) {
    final cubit = context.read<UpdateCubit>();
    final again = OutlinedButton(
      onPressed: cubit.check,
      child: const Text("Check again"),
    );
    Widget notes(UpdateInfo info) => TextButton(
      onPressed: () => _showNotes(context, info),
      child: const Text("What's new"),
    );
    return switch (state) {
      UpdateChecking() => const [],
      UpdateIdle() => [
        OutlinedButton(
          onPressed: cubit.check,
          child: const Text("Check for updates"),
        ),
      ],
      UpdateLatest() || UpdateFailed() => [again],
      UpdateAvailable(:final info) => [
        if (info.notes.isNotEmpty) notes(info),
        again,
        FilledButton(
          onPressed: () => _download(context, info),
          child: const Text("Download"),
        ),
      ],
      UpdateDownloading() => [
        TextButton(
          onPressed: cubit.cancelDownload,
          child: const Text("Cancel"),
        ),
      ],
      UpdateReady(:final info) => [
        if (info.notes.isNotEmpty) notes(info),
        again,
        FilledButton(
          onPressed: () => restartToUpdate(context),
          child: const Text("Restart and update"),
        ),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = context.watch<UpdateCubit>().state;
    final animate = !context.select<SettingsCubit, bool>(
      (c) => c.state.settings.reduceMotion,
    );
    final ready = state is UpdateReady;
    final failed = switch (state) {
      UpdateFailed() => true,
      UpdateAvailable(:final error) ||
      UpdateReady(:final error) => error != null,
      _ => false,
    };
    final actions = _actions(context, state);

    final label = Row(
      children: [
        Icon(_icon(state), size: 20, color: scheme.onSurface),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Updates",
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _status(state),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: failed ? scheme.error : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final buttons = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );

    return SettingsTarget(
      title: "Updates",
      child: AppCard(
        tint: ready ? scheme.primary : null,
        child: Stack(
          children: [
            if (state is UpdateChecking)
              Positioned.fill(child: UpdateSweep.checking(animate: animate)),
            if (state is UpdateDownloading)
              Positioned.fill(
                child: UpdateSweep.downloading(
                  progress: state.progress,
                  animate: animate,
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 560 && actions.length > 1) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [label, const SizedBox(height: 12), buttons],
                    );
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(
                      children: [
                        Expanded(child: label),
                        if (actions.isNotEmpty) ...[
                          const SizedBox(width: 16),
                          buttons,
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReleaseNotesView extends StatelessWidget {
  const _ReleaseNotesView({required this.notes});

  final String notes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = notes.split('\n');
    final children = <Widget>[];

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 8));
        continue;
      }

      final headingMatch = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line);
      if (headingMatch != null) {
        children.add(
          Padding(
            padding: EdgeInsets.only(top: children.isEmpty ? 0 : 8, bottom: 4),
            child: Text(
              headingMatch.group(2)!,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
        continue;
      }

      final bulletMatch = RegExp(r'^[-*]\s+(.+)$').firstMatch(line);
      if (bulletMatch != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: theme.textTheme.bodySmall),
                Expanded(
                  child: Text(
                    bulletMatch.group(1)!,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(line, style: theme.textTheme.bodySmall),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}
