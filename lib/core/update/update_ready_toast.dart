import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/router/app_router.dart';
import 'package:sshub/core/theme/app_theme.dart';
import 'package:sshub/core/update/update_cubit.dart';
import 'package:sshub/core/update/update_restart.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';

class UpdateReadyToast extends StatefulWidget {
  final Widget child;
  const UpdateReadyToast({super.key, required this.child});

  @override
  State<UpdateReadyToast> createState() => _UpdateReadyToastState();
}

class _UpdateReadyToastState extends State<UpdateReadyToast> {
  String? _dismissed;

  void _restart() {
    final context = AppRouter.navigatorKey.currentContext;
    if (context != null) restartToUpdate(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<UpdateCubit>().state;
    final reduceMotion = context.select<SettingsCubit, bool>(
      (c) => c.state.settings.reduceMotion,
    );
    final version = state is UpdateReady ? state.info.latestVersion : null;
    final visible = version != null && version != _dismissed;

    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child: SafeArea(
            child: Center(
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: reduceMotion ? 0 : 180),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: AnimatedBuilder(
                    animation: animation,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(0, 16 * (1 - animation.value)),
                      child: child,
                    ),
                    child: child,
                  ),
                ),
                child: visible
                    ? _Toast(
                        version: version,
                        onRestart: _restart,
                        onLater: () => setState(() => _dismissed = version),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Toast extends StatelessWidget {
  final String version;
  final VoidCallback onRestart;
  final VoidCallback onLater;
  const _Toast({
    required this.version,
    required this.onRestart,
    required this.onLater,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        side: BorderSide(color: scheme.primary),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.refreshCw, size: 20, color: scheme.primary),
            const SizedBox(width: 16),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "SSHub $version is ready",
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "Installs when you restart",
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            FilledButton(onPressed: onRestart, child: const Text("Restart")),
            const SizedBox(width: 4),
            TextButton(onPressed: onLater, child: const Text("Later")),
          ],
        ),
      ),
    );
  }
}
