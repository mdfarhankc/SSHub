import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sshub/core/logging/app_log.dart';

class UpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String notes;
  final String url;
  final bool updateAvailable;
  final UpdateAsset? installer;

  const UpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.notes,
    required this.url,
    required this.updateAvailable,
    this.installer,
  });
}

class UpdateAsset {
  final Uri url;
  final int size;
  final String sha256;

  const UpdateAsset({
    required this.url,
    required this.size,
    required this.sha256,
  });
}

class UpdateException implements Exception {
  final String message;
  const UpdateException(this.message);
}

class UpdateService {
  static const _repo = "mdfarhankc/SSHub";
  static const _releasesUrl = "https://github.com/$_repo/releases/latest";
  static const _installerName = "sshub-windows-setup.exe";
  static const _headers = {"User-Agent": "SSHub"};

  // The portable build has no uninstaller beside it and cannot be updated.
  late final bool canInstall =
      Platform.isWindows &&
      File(
        "${File(Platform.resolvedExecutable).parent.path}\\unins000.exe",
      ).existsSync();

  Future<UpdateInfo> check() async {
    final current = (await PackageInfo.fromPlatform()).version;

    final http.Response res;
    try {
      res = await http
          .get(
            Uri.parse("https://api.github.com/repos/$_repo/releases/latest"),
            headers: const {
              ..._headers,
              "Accept": "application/vnd.github+json",
            },
          )
          .timeout(const Duration(seconds: 15));
    } catch (e, st) {
      appLog("Update check failed", e, st);
      throw const UpdateException("No internet connection.");
    }

    if (res.statusCode == 404) {
      throw const UpdateException("No releases published yet.");
    }
    if (res.statusCode != 200) {
      throw const UpdateException("Could not reach the update server.");
    }

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final latest = ((json['tag_name'] as String?) ?? "").replaceFirst(
      RegExp(r'^v'),
      '',
    );

    return UpdateInfo(
      currentVersion: current,
      latestVersion: latest.isEmpty ? current : latest,
      notes: ((json['body'] as String?) ?? "").trim(),
      url: (json['html_url'] as String?) ?? _releasesUrl,
      updateAvailable: _isNewer(latest, current),
      installer: _installerFrom(json['assets']),
    );
  }

  UpdateAsset? _installerFrom(Object? assets) {
    if (assets is! List) return null;
    for (final asset in assets.whereType<Map<String, dynamic>>()) {
      if (asset['name'] != _installerName) continue;
      final url = Uri.tryParse(asset['browser_download_url'] as String? ?? "");
      final digest = asset['digest'] as String? ?? "";
      if (url == null || !url.isScheme("https")) return null;
      if (!digest.startsWith("sha256:")) return null;
      return UpdateAsset(
        url: url,
        size: (asset['size'] as num?)?.toInt() ?? 0,
        sha256: digest.substring("sha256:".length).toLowerCase(),
      );
    }
    return null;
  }

  // Closing [client] cancels the download.
  Future<File> download(
    UpdateInfo info,
    http.Client client, {
    required void Function(double progress) onProgress,
  }) async {
    final asset = info.installer!;
    final folder = Directory(
      "${(await getApplicationSupportDirectory()).path}/updates",
    );
    await folder.create(recursive: true);
    final version = info.latestVersion.replaceAll(RegExp(r'[^\w.\-]'), '_');
    final target = File("${folder.path}/sshub-$version-setup.exe");
    if (await isIntact(target, asset)) return target;
    await _clear(folder);

    final part = File(
      "${target.path}.${DateTime.now().microsecondsSinceEpoch}.part",
    );
    final out = part.openWrite();
    try {
      final res = await client
          .send(http.Request("GET", asset.url)..headers.addAll(_headers))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw const UpdateException("Could not download the update.");
      }
      final total = asset.size > 0 ? asset.size : (res.contentLength ?? 0);
      var received = 0;
      await out.addStream(
        res.stream.timeout(const Duration(seconds: 30)).map((chunk) {
          received += chunk.length;
          if (total > 0) onProgress((received / total).clamp(0.0, 1.0));
          return chunk;
        }),
      );
      await out.close();
      if (!await isIntact(part, asset)) {
        throw const UpdateException("The download was damaged. Try again.");
      }
      return await part.rename(target.path);
    } catch (_) {
      try {
        await out.close();
      } catch (_) {}
      await _deleteQuietly(part);
      rethrow;
    }
  }

  Future<bool> isIntact(File file, UpdateAsset asset) async {
    if (!await file.exists()) return false;
    final sink = Sha256().newHashSink();
    await file.openRead().forEach(sink.add);
    sink.close();
    final hash = await sink.hash();
    final hex = [
      for (final b in hash.bytes) b.toRadixString(16).padLeft(2, '0'),
    ].join();
    return hex == asset.sha256;
  }

  // Returns false when the Windows admin prompt is declined.
  Future<bool> launchInstaller(File installer, UpdateAsset asset) async {
    if (!await isIntact(installer, asset)) {
      throw const UpdateException("The download was damaged. Try again.");
    }
    final path = installer.absolute.path
        .replaceAll('/', r'\')
        .replaceAll("'", "''");
    // CreateProcess cannot elevate, Start-Process can.
    final result = await Process.run("powershell.exe", [
      "-NoProfile",
      "-NonInteractive",
      "-Command",
      "\$ErrorActionPreference='Stop'; "
          "Start-Process -FilePath '$path' -ArgumentList '/SILENT','/NORESTART'",
    ]);
    if (result.exitCode != 0) {
      appLog("Installer did not start", result.stderr);
    }
    return result.exitCode == 0;
  }

  Future<void> _clear(Directory folder) async {
    await for (final entry in folder.list()) {
      if (entry is File) await _deleteQuietly(entry);
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (e, st) {
      appLog("Could not delete an old update", e, st);
    }
  }

  bool _isNewer(String latest, String current) {
    List<int> parts(String v) =>
        v.split('-').first.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final a = parts(latest);
    final b = parts(current);
    for (var i = 0; i < a.length || i < b.length; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}
