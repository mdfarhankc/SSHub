import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';

class SettingsJump {
  final String title;
  SettingsJump(this.title);
}

class SettingsJumpScope extends InheritedWidget {
  final SettingsJump? jump;
  const SettingsJumpScope({
    super.key,
    required this.jump,
    required super.child,
  });

  static SettingsJump? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsJumpScope>()?.jump;

  @override
  bool updateShouldNotify(SettingsJumpScope oldWidget) =>
      !identical(jump, oldWidget.jump);
}

// Scrolls into view and flashes when a search result names it.
class SettingsTarget extends StatefulWidget {
  final String title;
  final Widget child;
  const SettingsTarget({super.key, required this.title, required this.child});

  @override
  State<SettingsTarget> createState() => _SettingsTargetState();
}

class _SettingsTargetState extends State<SettingsTarget> {
  SettingsJump? _handled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final jump = SettingsJumpScope.of(context);
    if (jump == null || jump.title != widget.title) {
      _handled = null;
      return;
    }
    if (identical(jump, _handled)) return;
    _handled = jump;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  void _reveal() {
    if (!mounted) return;
    final still = context.read<SettingsCubit>().state.settings.reduceMotion;
    Scrollable.ensureVisible(
      context,
      alignment: 0.3,
      duration: Duration(milliseconds: still ? 0 : 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Stack(
      children: [
        widget.child,
        if (_handled != null)
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                key: ObjectKey(_handled),
                tween: Tween(begin: 1, end: 0),
                duration: const Duration(milliseconds: 1600),
                curve: Curves.easeIn,
                builder: (_, strength, _) => DecoratedBox(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2 * strength),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
