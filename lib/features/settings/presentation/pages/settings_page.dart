import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';
import 'package:sshub/core/update/update_cubit.dart';
import 'package:sshub/core/widgets/content_app_bar.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/settings/presentation/pages/settings_detail_page.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_search_field.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_section.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_target.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_theme.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  static const route = "/settings";

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  // Two panes once there is room for a list beside the detail.
  static const _twoPaneWidth = 840.0;
  final _search = TextEditingController();
  String _selected = "Appearance";
  SettingsJump? _jump;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(SettingsMatch match, {required bool twoPane}) {
    final item = match.item;
    final jump = item == null ? null : SettingsJump(item.target);
    if (twoPane) {
      setState(() {
        _selected = match.section.title;
        _jump = jump;
      });
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsDetailPage(section: match.section, jump: jump),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Scoped so typing in a detail field does not rebuild the whole page and
    // steal focus from the input.
    final (appLock, still) = context.select<SettingsCubit, (bool, bool)>(
      (c) => (c.state.settings.appLockEnabled, c.state.settings.reduceMotion),
    );
    final sections = buildSettingsSections(
      appLockEnabled: appLock,
      canUpdate: context.read<UpdateCubit>().canInstall,
    );
    final current = sections.firstWhere(
      (s) => s.title == _selected,
      orElse: () => sections.first,
    );
    final searching = _search.text.trim().isNotEmpty;
    final matches = searchSettings(sections, _search.text);

    final twoPane = MediaQuery.sizeOf(context).width >= _twoPaneWidth;

    return Scaffold(
      appBar: twoPane ? null : const ContentAppBar("Settings"),
      body: SafeArea(
        child: Builder(
          builder: (context) {
            final sidebar = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (twoPane) const _SidebarHeader(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: SettingsSearchField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: () {
                      if (matches.isEmpty) return;
                      _open(matches.first, twoPane: twoPane);
                    },
                  ),
                ),
                Expanded(
                  child: searching
                      ? _Results(
                          matches: matches,
                          onTap: (m) => _open(m, twoPane: twoPane),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          children: [
                            for (final section in sections)
                              _SectionTile(
                                section: section,
                                selected: twoPane && section == current,
                                compact: twoPane,
                                onTap: () => _open((
                                  section: section,
                                  item: null,
                                ), twoPane: twoPane),
                              ),
                          ],
                        ),
                ),
              ],
            );
            if (!twoPane) return sidebar;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppTheme.maxContentWidth,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 272, child: sidebar),
                    Expanded(
                      child: SettingsJumpScope(
                        jump: _jump,
                        child: AnimatedSwitcher(
                          duration: Duration(milliseconds: still ? 0 : 180),
                          layoutBuilder: (current, previous) => Stack(
                            fit: StackFit.expand,
                            children: [...previous, ?current],
                          ),
                          child: _DetailPane(
                            key: ValueKey(current.title),
                            section: current,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SidebarHeader extends StatelessWidget {
  const _SidebarHeader();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
    child: Row(
      children: [
        const BackButton(),
        const SizedBox(width: 4),
        Text(
          "Settings",
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _SectionTile extends StatelessWidget {
  final SettingsSection section;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _SectionTile({
    required this.section,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? scheme.surfaceContainerHigh : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              if (selected)
                Container(
                  width: 3,
                  height: 22,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: compact ? 8 : 14,
                ),
                child: Row(
                  children: [
                    Icon(
                      section.icon,
                      size: 20,
                      color: selected ? scheme.primary : scheme.onSurface,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            section.title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (!compact)
                            Text(
                              section.subtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!compact)
                      Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  final List<SettingsMatch> matches;
  final ValueChanged<SettingsMatch> onTap;
  const _Results({required this.matches, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (matches.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          "No settings found",
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      itemCount: matches.length,
      itemBuilder: (context, i) {
        final (:section, :item) = matches[i];
        return ListTile(
          dense: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          leading: Icon(section.icon, size: 18, color: scheme.onSurface),
          title: Text(item?.title ?? section.title),
          subtitle: Text(item == null ? section.subtitle : section.title),
          onTap: () => onTap(matches[i]),
        );
      },
    );
  }
}

class _DetailPane extends StatelessWidget {
  final SettingsSection section;
  const _DetailPane({super.key, required this.section});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 12, 16, 64),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 940),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                section.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              SettingsTheme(child: Builder(builder: section.body)),
            ],
          ),
        ),
      ),
    );
  }
}
