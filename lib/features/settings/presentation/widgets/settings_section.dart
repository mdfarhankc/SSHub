import 'dart:io';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/security/secure_platform.dart';
import 'package:sshub/core/shortcuts/shortcut_actions.dart';
import 'package:sshub/features/settings/presentation/sections/about_section.dart';
import 'package:sshub/features/settings/presentation/sections/appearance_section.dart';
import 'package:sshub/features/settings/presentation/sections/connections_section.dart';
import 'package:sshub/features/settings/presentation/sections/data_section.dart';
import 'package:sshub/features/settings/presentation/sections/files_section.dart';
import 'package:sshub/features/settings/presentation/sections/known_hosts_section.dart';
import 'package:sshub/features/settings/presentation/sections/security_section.dart';
import 'package:sshub/features/settings/presentation/sections/shortcuts_section.dart';

// A searchable setting. [target] is the row title to jump to, and must match
// the title used on the page.
class SettingsItem {
  final String title;
  final String keywords;
  final String target;
  const SettingsItem(this.title, {this.keywords = "", String? target})
    : target = target ?? title;
}

class SettingsSection {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<SettingsItem> items;
  final WidgetBuilder body;

  const SettingsSection({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.items,
    required this.body,
  });
}

typedef SettingsMatch = ({SettingsSection section, SettingsItem? item});

List<SettingsMatch> searchSettings(
  List<SettingsSection> sections,
  String query,
) {
  final words = query.toLowerCase().split(RegExp(r'\s+'))
    ..removeWhere((w) => w.isEmpty);
  if (words.isEmpty) return const [];
  bool hit(String text) {
    final lower = text.toLowerCase();
    return words.every(lower.contains);
  }

  final byTitle = <SettingsMatch>[];
  final byKeyword = <SettingsMatch>[];
  for (final section in sections) {
    if (hit(section.title)) byTitle.add((section: section, item: null));
    for (final item in section.items) {
      if (hit(item.title)) {
        byTitle.add((section: section, item: item));
      } else if (hit("${item.title} ${item.keywords} ${section.title}")) {
        byKeyword.add((section: section, item: item));
      }
    }
  }
  return [...byTitle, ...byKeyword];
}

List<SettingsSection> buildSettingsSections({
  required bool appLockEnabled,
  required bool canUpdate,
}) {
  final desktop = !Platform.isAndroid && !Platform.isIOS;
  // These rows only exist while app lock is on.
  final lockTarget = appLockEnabled ? null : "App lock";
  return [
    SettingsSection(
      icon: LucideIcons.palette,
      title: "Appearance",
      subtitle: "Theme, terminal font and size",
      items: [
        const SettingsItem("Theme", keywords: "dark light mode system"),
        const SettingsItem("Zoom", keywords: "scale text size interface"),
        const SettingsItem("Font family", keywords: "terminal typeface"),
        const SettingsItem("Font size", keywords: "terminal text"),
        const SettingsItem("Color scheme", keywords: "terminal palette colour"),
        const SettingsItem("Scrollback", keywords: "terminal history lines"),
        const SettingsItem("Cursor style", keywords: "terminal block bar"),
        const SettingsItem("Visual bell", keywords: "terminal flash"),
        const SettingsItem("Sound bell", keywords: "terminal beep"),
        const SettingsItem("Close session on back", keywords: "disconnect tab"),
        if (desktop) ...[
          const SettingsItem("Copy on select", keywords: "clipboard mouse"),
          const SettingsItem("Paste on right-click", keywords: "clipboard"),
        ],
        const SettingsItem("Reduce motion", keywords: "animation"),
      ],
      body: (_) => const AppearanceSection(),
    ),
    SettingsSection(
      icon: LucideIcons.folder,
      title: "Files",
      subtitle: "Downloads and browser defaults",
      items: const [
        SettingsItem("Download folder", keywords: "location path save"),
        SettingsItem("Read-only by default", keywords: "sftp lock"),
        SettingsItem("Show hidden files", keywords: "dotfiles sftp"),
        SettingsItem("Grid view", keywords: "list layout sftp"),
        SettingsItem("Maximum file size", keywords: "viewer limit mb"),
      ],
      body: (_) => const FilesSection(),
    ),
    SettingsSection(
      icon: LucideIcons.network,
      title: "Connections",
      subtitle: "Defaults for new servers",
      items: const [
        SettingsItem("Default port", keywords: "ssh 22"),
        SettingsItem("Default username", keywords: "user login"),
      ],
      body: (_) => const ConnectionsSection(),
    ),
    // Keyboard shortcuts need a physical keyboard, so desktop only.
    if (desktop)
      SettingsSection(
        icon: LucideIcons.keyboard,
        title: "Shortcuts",
        subtitle: "Customise keyboard shortcuts",
        items: [
          for (final def in kShortcutDefs)
            SettingsItem(def.label, keywords: "keyboard key ${def.category}"),
        ],
        body: (_) => const ShortcutsSection(),
      ),
    // App lock relies on the device biometric stack, which Linux lacks.
    if (!Platform.isLinux)
      SettingsSection(
        icon: LucideIcons.shieldCheck,
        title: "Security",
        subtitle: "App lock and secret reveals",
        items: [
          const SettingsItem("App lock", keywords: "biometric fingerprint pin"),
          if (SecurePlatform.canBlockScreenshots)
            const SettingsItem("Block screenshots", keywords: "recording"),
          SettingsItem("Auto-lock", keywords: "idle time", target: lockTarget),
          SettingsItem("Lock password reveal", target: lockTarget),
          SettingsItem("Lock snippet reveal", target: lockTarget),
          SettingsItem("Locked tags", keywords: "hide", target: lockTarget),
        ],
        body: (_) => const SecuritySection(),
      ),
    SettingsSection(
      icon: LucideIcons.fingerprint,
      title: "Known hosts",
      subtitle: "Remembered SSH host keys",
      items: const [],
      body: (_) => const KnownHostsSection(),
    ),
    SettingsSection(
      icon: LucideIcons.database,
      title: "Data",
      subtitle: "Backup, restore, import and clear your data",
      items: const [
        SettingsItem("Export backup", keywords: "save transfer"),
        SettingsItem("Import backup", keywords: "restore load"),
        SettingsItem("Import SSH config", keywords: "openssh servers hosts"),
        SettingsItem("Delete all data", keywords: "clear wipe reset erase"),
      ],
      body: (_) => const DataSection(),
    ),
    SettingsSection(
      icon: LucideIcons.info,
      title: "About",
      subtitle: "Version and updates",
      items: [
        const SettingsItem("Updates", keywords: "version upgrade check"),
        if (canUpdate)
          const SettingsItem(
            "Download updates automatically",
            keywords: "auto version",
          ),
        const SettingsItem("Report a bug", keywords: "github issue problem"),
        const SettingsItem(
          "Suggest something",
          keywords: "github feature idea",
        ),
        const SettingsItem("Release notes", keywords: "github what's new"),
        const SettingsItem("Website", keywords: "link"),
        const SettingsItem("Command guide", keywords: "link linux docker"),
      ],
      body: (_) => const AboutSection(),
    ),
  ];
}
