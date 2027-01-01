import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sshub/core/di/service_locator.dart';
import 'package:sshub/core/logging/app_log.dart';
import 'package:sshub/core/widgets/app_card.dart';
import 'package:sshub/core/widgets/app_form_sheet.dart';
import 'package:sshub/core/widgets/app_snack_bar.dart';
import 'package:sshub/core/widgets/blurred_bottom_sheet.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/ssh/data/datasources/ssh_config_reader.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_config_host.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/presentation/bloc/server_list_bloc.dart';
import 'package:uuid/uuid.dart';

Future<bool> importSshConfig(BuildContext context) async {
  var hosts = await sl<SshConfigReader>().readDefault();
  if (hosts.isEmpty) {
    try {
      final picked = await _pickConfig();
      if (picked == null) return false;
      hosts = picked;
    } on FileSystemException catch (e, st) {
      appLog("SSH config import failed", e, st);
      if (context.mounted) {
        showAppSnackBar(context, _unreadable, success: false);
      }
      return false;
    }
    if (!context.mounted) return false;
    if (hosts.isEmpty) {
      showAppSnackBar(context, _noServers, success: false);
      return false;
    }
  }
  if (!context.mounted) return false;
  final servers = await showBlurredBottomSheet<List<SshServer>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SshConfigImportSheet(hosts: hosts),
  );
  if (servers == null || !context.mounted) return false;
  context.read<ServerListBloc>().add(ServersImported(servers));
  showAppSnackBar(
    context,
    servers.length == 1
        ? "Added ${servers.first.label}"
        : "Added ${servers.length} servers",
  );
  return true;
}

const _unreadable = "Could not read that file.";
const _noServers = "No servers found in that file.";

Future<List<SshConfigHost>?> _pickConfig() async {
  final result = await FilePicker.pickFiles(
    dialogTitle: "Choose your SSH config file",
  );
  final path = result.firstOrNull?.path;
  return path == null ? null : sl<SshConfigReader>().read(path);
}

class SshConfigImportSheet extends StatefulWidget {
  final List<SshConfigHost> hosts;
  const SshConfigImportSheet({super.key, required this.hosts});

  @override
  State<SshConfigImportSheet> createState() => _SshConfigImportSheetState();
}

class _SshConfigImportSheetState extends State<SshConfigImportSheet> {
  late List<SshConfigHost> _hosts;
  late Set<String> _selected;
  String? _error;

  late final _existing = {
    for (final s in context.read<ServerListBloc>().state.servers)
      (s.host.toLowerCase(), s.port, s.username),
  };

  late final String _defaultUsername = () {
    final saved = context
        .read<SettingsCubit>()
        .state
        .settings
        .defaultUsername
        .trim();
    return saved.isEmpty ? SshConfigReader.localUsername : saved;
  }();

  @override
  void initState() {
    super.initState();
    _show(widget.hosts);
  }

  void _show(List<SshConfigHost> hosts) {
    _hosts = hosts;
    final seen = {..._existing};
    _selected = {
      for (final h in hosts)
        if (!h.needsJumpHost && h.username != 'git' && seen.add(_address(h)))
          h.alias,
    };
  }

  String _username(SshConfigHost h) => h.username ?? _defaultUsername;

  (String, int, String) _address(SshConfigHost h) =>
      (h.host.toLowerCase(), h.port, _username(h));

  bool _isAdded(SshConfigHost h) => _existing.contains(_address(h));

  Future<void> _chooseFile() async {
    try {
      final hosts = await _pickConfig();
      if (hosts == null || !mounted) return;
      setState(() {
        _error = hosts.isEmpty ? _noServers : null;
        if (hosts.isNotEmpty) _show(hosts);
      });
    } on FileSystemException catch (e, st) {
      appLog("SSH config import failed", e, st);
      if (mounted) setState(() => _error = _unreadable);
    }
  }

  void _import() => Navigator.pop(context, [
    for (final h in _hosts)
      if (_selected.contains(h.alias))
        h.toServer(id: const Uuid().v7(), defaultUsername: _defaultUsername),
  ]);

  String _note(SshConfigHost h) {
    if (_isAdded(h)) return "Already added";
    if (h.needsJumpHost) return "Uses a jump host, not supported yet";
    return switch (h.key) {
      SshConfigKey.ready => "Key: ${h.keyName}",
      SshConfigKey.encrypted => "Key: ${h.keyName}, add its passphrase later",
      SshConfigKey.unreadable => "Could not read ${h.keyName}, add it later",
      SshConfigKey.none => "No key, add a password later",
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final available = {
      for (final h in _hosts)
        if (!_isAdded(h)) h.alias,
    };
    final allSelected =
        available.isNotEmpty && _selected.length == available.length;
    final count = _selected.length;
    return AppFormSheet(
      icon: LucideIcons.fileDown,
      title: "Import SSH config",
      subtitle: "Choose the servers to add",
      confirmLabel: switch (count) {
        0 => "Add servers",
        1 => "Add 1 server",
        _ => "Add $count servers",
      },
      onConfirm: count == 0 ? null : _import,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: available.isEmpty
                    ? null
                    : () => setState(
                        () => _selected = allSelected ? {} : {...available},
                      ),
                child: Text(allSelected ? "Clear selection" : "Select all"),
              ),
              TextButton.icon(
                onPressed: _chooseFile,
                icon: const Icon(LucideIcons.folderOpen, size: 18),
                label: const Text("Choose another file"),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_error!, style: TextStyle(color: scheme.error)),
            ),
          const SizedBox(height: 8),
          for (final h in _hosts) ...[
            _HostTile(
              title: h.alias,
              address: "${_username(h)}@${h.host}:${h.port}",
              note: _note(h),
              selected: _selected.contains(h.alias),
              onChanged: _isAdded(h)
                  ? null
                  : (on) => setState(
                      () => on
                          ? _selected.add(h.alias)
                          : _selected.remove(h.alias),
                    ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _HostTile extends StatelessWidget {
  final String title;
  final String address;
  final String note;
  final bool selected;
  final ValueChanged<bool>? onChanged;

  const _HostTile({
    required this.title,
    required this.address,
    required this.note,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Opacity(
      opacity: onChanged == null ? 0.55 : 1,
      child: AppCard(
        child: CheckboxListTile(
          value: selected,
          onChanged: onChanged == null ? null : (v) => onChanged(v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(title),
          subtitle: Text("$address\n$note"),
          isThreeLine: true,
        ),
      ),
    );
  }
}
