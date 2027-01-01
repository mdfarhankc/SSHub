import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

import 'package:sshub/core/logging/app_log.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_config_host.dart';

class SshConfigReader {
  final String? _home;

  SshConfigReader({String? home}) : _home = home ?? _userHome();

  static const _maxBytes = 1024 * 1024;
  static const _maxIncludeDepth = 8;
  static const _defaultKeys = ['id_ed25519', 'id_ecdsa', 'id_rsa'];

  // The macOS sandbox and phones keep ~/.ssh out of reach.
  static String? _userHome() {
    if (Platform.isWindows) return Platform.environment['USERPROFILE'];
    if (Platform.isLinux) return Platform.environment['HOME'];
    return null;
  }

  static String get localUsername =>
      Platform.environment[Platform.isWindows ? 'USERNAME' : 'USER'] ?? '';

  Future<List<SshConfigHost>> readDefault() async {
    final home = _home;
    if (home == null) return const [];
    final file = File('$home/.ssh/config');
    try {
      return await file.exists() ? await read(file.path) : const [];
    } on FileSystemException catch (e, st) {
      appLog("Could not read the SSH config", e, st);
      return const [];
    }
  }

  Future<List<SshConfigHost>> read(String path) async {
    final blocks = <_Block>[];
    await _parse(File(path), _Block(const ['*']), blocks, 0);
    final aliases = {
      for (final block in blocks)
        for (final pattern in block.patterns)
          if (!pattern.contains(RegExp('[*?!]'))) pattern,
    };
    return [for (final alias in aliases) await _resolve(alias, blocks)];
  }

  Future<void> _parse(
    File file,
    _Block start,
    List<_Block> blocks,
    int depth,
  ) async {
    if (await file.length() > _maxBytes) {
      throw FileSystemException("Too large for an SSH config", file.path);
    }
    final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    var block = start;
    blocks.add(block);
    for (final line in const LineSplitter().convert(text)) {
      final option = _option(line);
      if (option == null) continue;
      final (name, values) = option;
      switch (name) {
        case 'host':
          blocks.add(block = _Block(values));
        case 'match':
          final all = values.length == 1 && values.first.toLowerCase() == 'all';
          blocks.add(block = _Block(all ? const ['*'] : const []));
        case 'include':
          if (depth >= _maxIncludeDepth) continue;
          for (final value in values) {
            for (final included in await _included(value, file.parent.path)) {
              try {
                await _parse(
                  included,
                  _Block(block.patterns),
                  blocks,
                  depth + 1,
                );
              } on FileSystemException catch (e, st) {
                appLog("Skipped an included SSH config", e, st);
              }
            }
          }
          blocks.add(block = _Block(block.patterns));
        default:
          block.options.add((name, values.join(' ')));
      }
    }
  }

  static (String, List<String>)? _option(String line) {
    final text = line.replaceFirst('\uFEFF', '').trim();
    if (text.isEmpty || text.startsWith('#')) return null;
    final match = RegExp(r'^([A-Za-z]+)(?:\s*=\s*|\s+)(.+)$').firstMatch(text);
    if (match == null) return null;
    final values = <String>[];
    for (final m in RegExp(r'"([^"]*)"|(\S+)').allMatches(match[2]!)) {
      if (m[2]?.startsWith('#') ?? false) break;
      values.add(m[1] ?? m[2]!);
    }
    return values.isEmpty ? null : (match[1]!.toLowerCase(), values);
  }

  Future<List<File>> _included(String value, String folder) async {
    final path = _absolute(
      _expandHome(value),
      _home == null ? folder : '$_home/.ssh',
    ).replaceAll('\\', '/');
    final slash = path.lastIndexOf('/');
    final name = path.substring(slash + 1);
    if (!name.contains(RegExp('[*?]'))) {
      final file = File(path);
      return await file.exists() ? [file] : const [];
    }
    final parent = Directory(path.substring(0, slash));
    if (!await parent.exists()) return const [];
    final pattern = _glob(name);
    final files = [
      await for (final entry in parent.list())
        if (entry is File && pattern.hasMatch(_fileName(entry.path))) entry,
    ];
    return files..sort((a, b) => a.path.compareTo(b.path));
  }

  Future<SshConfigHost> _resolve(String alias, List<_Block> blocks) async {
    final options = <String, String>{};
    final keyPaths = <String>[];
    for (final block in blocks) {
      if (!block.matches(alias)) continue;
      for (final (name, value) in block.options) {
        if (name == 'identityfile') {
          keyPaths.add(value);
        } else {
          options.putIfAbsent(name, () => value);
        }
      }
    }

    final host = (options['hostname'] ?? alias)
        .replaceAll('%h', alias)
        .replaceAll('%%', '%');
    final username = options['user'];
    final (key, keyName, privateKey) = await _key([
      for (final path in keyPaths)
        if (path.toLowerCase() != 'none')
          _expandHome(path)
              .replaceAll('%d', _home ?? '~')
              .replaceAll('%h', host)
              .replaceAll('%n', alias)
              .replaceAll('%r', username ?? localUsername)
              .replaceAll('%u', localUsername),
    ], useDefaults: keyPaths.isEmpty);

    bool isSet(String name) =>
        (options[name] ?? 'none').toLowerCase() != 'none';
    return SshConfigHost(
      alias: alias,
      host: host,
      port: int.tryParse(options['port'] ?? '') ?? 22,
      username: username,
      key: key,
      keyName: keyName,
      privateKey: privateKey,
      needsJumpHost: isSet('proxyjump') || isSet('proxycommand'),
    );
  }

  Future<(SshConfigKey, String, String)> _key(
    List<String> paths, {
    required bool useDefaults,
  }) async {
    final folder = _home == null ? null : '$_home/.ssh';
    final candidates = [
      for (final path in paths) folder == null ? path : _absolute(path, folder),
      if (useDefaults && folder != null)
        for (final name in _defaultKeys) '$folder/$name',
    ];
    for (final path in candidates) {
      try {
        final file = File(path);
        if (!await file.exists() || await file.length() > _maxBytes) continue;
        final pem = await file.readAsString();
        return (
          SSHKeyPair.isEncryptedPem(pem)
              ? SshConfigKey.encrypted
              : SshConfigKey.ready,
          _fileName(path),
          pem,
        );
      } catch (e, st) {
        appLog("Could not use the key ${_fileName(path)}", e, st);
      }
    }
    return paths.isEmpty
        ? (SshConfigKey.none, '', '')
        : (SshConfigKey.unreadable, _fileName(paths.first), '');
  }

  String _expandHome(String path) =>
      _home != null && (path == '~' || path.startsWith(RegExp(r'~[/\\]')))
      ? '$_home${path.substring(1)}'
      : path;

  static String _absolute(String path, String folder) =>
      path.startsWith(RegExp(r'[/\\~]|[A-Za-z]:')) ? path : '$folder/$path';

  static String _fileName(String path) => path.split(RegExp(r'[/\\]')).last;

  static RegExp _glob(String pattern) => RegExp(
    '^${RegExp.escape(pattern).replaceAll(r'\*', '.*').replaceAll(r'\?', '.')}\$',
  );
}

class _Block {
  final List<String> patterns;
  final options = <(String, String)>[];
  _Block(this.patterns);

  bool matches(String alias) {
    bool hit(String pattern) => SshConfigReader._glob(pattern).hasMatch(alias);
    final excluded = patterns.any(
      (p) => p.startsWith('!') && hit(p.substring(1)),
    );
    return !excluded && patterns.any((p) => !p.startsWith('!') && hit(p));
  }
}
