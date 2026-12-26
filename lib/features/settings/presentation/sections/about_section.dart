import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sshub/core/app_info.dart';
import 'package:sshub/core/logging/app_log.dart';
import 'package:sshub/core/update/update_cubit.dart';
import 'package:sshub/core/widgets/app_snack_bar.dart';
import 'package:sshub/core/widgets/brand_title.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_group.dart';
import 'package:sshub/features/settings/presentation/widgets/settings_row.dart';
import 'package:sshub/features/settings/presentation/widgets/update_check_tile.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  static const _repo = "https://github.com/mdfarhankc/SSHub";
  static const _site = "https://mdfarhankc.github.io/SSHub/";

  static String get _bugReportUrl => Uri.parse("$_repo/issues/new")
      .replace(
        queryParameters: {
          "template": "bug_report.yml",
          "version": AppInfo.version,
        },
      )
      .toString();

  Future<void> _open(BuildContext context, String url) async {
    try {
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && context.mounted) {
        showAppSnackBar(context, "Could not open link", success: false);
      }
    } catch (e, st) {
      appLog("Open link failed", e, st);
      if (context.mounted) {
        showAppSnackBar(context, "Could not open link", success: false);
      }
    }
  }

  Future<void> _copyVersion(BuildContext context) async {
    await Clipboard.setData(
      const ClipboardData(text: "SSHub ${AppInfo.version}"),
    );
    if (context.mounted) showAppSnackBar(context, "Copied to clipboard");
  }

  Widget _link(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String url,
  }) => SettingsRow(
    icon: icon,
    title: title,
    subtitle: subtitle,
    keepInline: true,
    onTap: () => _open(context, url),
    control: Icon(
      LucideIcons.externalLink,
      size: 18,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final update = context.read<UpdateCubit>();
    final autoDownload = context.select<SettingsCubit, bool>(
      (c) => c.state.settings.autoDownloadUpdates,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Brand(),
        const SizedBox(height: 20),
        SettingsGroup(
          children: [
            SettingsRow(
              icon: LucideIcons.appWindow,
              title: "SSHub",
              subtitle: "Version ${AppInfo.version}",
              keepInline: true,
              control: OutlinedButton(
                onPressed: () => _copyVersion(context),
                child: const Text("Copy"),
              ),
            ),
            const UpdateCheckTile(),
            if (update.canInstall)
              SettingsRow(
                icon: LucideIcons.download,
                title: "Download updates automatically",
                subtitle:
                    "Checks when SSHub starts. You choose when to install.",
                keepInline: true,
                control: Switch(
                  value: autoDownload,
                  onChanged: (enabled) {
                    context.read<SettingsCubit>().updateAutoDownloadUpdates(
                      enabled,
                    );
                    if (enabled) update.checkInBackground();
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 28),
        SettingsGroup(
          label: "GitHub",
          children: [
            _link(
              context,
              icon: LucideIcons.star,
              title: "Star it on GitHub",
              subtitle: "If SSHub is useful to you, it helps others find it.",
              url: _repo,
            ),
            _link(
              context,
              icon: LucideIcons.messageSquare,
              title: "Report a bug",
              subtitle: "Your SSHub version is filled in. Check it and send.",
              url: _bugReportUrl,
            ),
            _link(
              context,
              icon: LucideIcons.sparkles,
              title: "Suggest something",
              subtitle: "Tell me what would make SSHub better.",
              url: "$_repo/issues/new?template=feature_request.yml",
            ),
            _link(
              context,
              icon: LucideIcons.scrollText,
              title: "Release notes",
              subtitle: "What is new in ${AppInfo.version}.",
              url: "$_repo/releases/tag/v${AppInfo.version}",
            ),
          ],
        ),
        const SizedBox(height: 28),
        SettingsGroup(
          label: "Links",
          children: [
            _link(
              context,
              icon: LucideIcons.globe,
              title: "Website",
              subtitle: "mdfarhankc.github.io/SSHub",
              url: _site,
            ),
            _link(
              context,
              icon: LucideIcons.bookOpen,
              title: "Command guide",
              subtitle: "Everyday Linux, Docker, Postgres and Git commands.",
              url: "${_site}guide",
            ),
            _link(
              context,
              icon: LucideIcons.code,
              title: "Developer",
              subtitle: "Mohammed Farhan K C. github.com/mdfarhankc",
              url: "https://github.com/mdfarhankc",
            ),
          ],
        ),
      ],
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // The asset is padded for launcher icons, so crop to the mark.
        ClipRect(
          child: SizedBox.square(
            dimension: 56,
            child: Transform.scale(
              scale: 2.5,
              child: Image.asset(
                "assets/icon/icon_green_fg.png",
                filterQuality: FilterQuality.medium,
                cacheWidth: 420,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        BrandTitle(style: Theme.of(context).textTheme.headlineMedium),
      ],
    );
  }
}
