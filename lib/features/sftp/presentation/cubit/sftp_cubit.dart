import 'dart:async';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';

import 'package:sshub/core/format/elapsed.dart';
import 'package:sshub/core/logging/app_log.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/sftp/domain/entities/remote_file.dart';
import 'package:sshub/features/sftp/domain/entities/remote_path.dart';
import 'package:sshub/features/sftp/domain/repositories/sftp_repository.dart';
import 'package:sshub/features/sftp/domain/usecases/open_sftp_session.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_connection_repository.dart';

part 'sftp_state.dart';

class SftpCubit extends Cubit<SftpState> {
  final OpenSftpSession _openSession;
  final SettingsCubit _settings;
  final SshServer server;
  SftpSession? _session;

  // Opened by the first transfer and kept until the tab closes.
  SftpSession? _transfers;

  // isClosed only flips once close() has finished awaiting, so a session
  // landing mid-dispose would still look live.
  bool _disposing = false;

  // Progress fires per chunk, which is far more often than the UI can use, so
  // emits are limited to one every 100ms plus a final one at completion.
  static const _progressInterval = Duration(milliseconds: 100);
  DateTime _lastTick = DateTime.fromMillisecondsSinceEpoch(0);

  // The folder currently being listed, so a slower earlier request cannot
  // land after a newer one.
  String? _loadingPath;

  SftpCubit(this._openSession, this.server, this._settings)
    : super(_initial(_settings)) {
    connect();
  }

  // Every state that starts over has to carry the remembered view options
  // rather than fall back to the defaults.
  static SftpState _initial(SettingsCubit settings) => SftpState(
    showHidden: settings.state.settings.sftpShowHidden,
    gridView: settings.state.settings.sftpGridView,
    readOnly: settings.state.settings.sftpReadOnly,
  );

  // Lent to the file viewer so it reads over this channel. The viewer must not
  // close it; the browser owns it.
  SftpSession? get session => _session;

  Future<void> connect() async {
    emit(_initial(_settings));
    // A reconnect starts clean: nothing from the old session stays queued.
    _queue.clear();
    _resumers.clear();
    _abortRetries = false;
    _doneOk = 0;
    _doneFailed.clear();
    // Try Again comes back through here, and nothing else closes the previous
    // attempt's connection.
    await _session?.close();
    _session = null;
    await _transfers?.close();
    _transfers = null;
    try {
      final session = await _openSession(server);
      // The page can be popped while the connection is still in flight.
      if (_disposing || isClosed) {
        await session.close();
        return;
      }
      _session = session;
      await _load(await session.home());
    } on SshConnectionException catch (e) {
      _fail(e.message);
    } on StateError catch (e) {
      _fail(e.message);
    } catch (e, st) {
      appLog("Open SFTP session failed", e, st);
      _fail("Could not open a file session.");
    }
  }

  Future<void> openDirectory(RemoteFile file) async {
    if (file.isDirectory) await _load(file.path);
  }

  Future<void> refresh() => _load(state.path);

  Future<void> goUp() async {
    if (!state.isRoot) await _load(RemotePath.parentOf(state.path));
  }

  Future<void> goToPath(String path) async {
    var target = path.trim();
    if (target.isEmpty) return;
    if (!target.startsWith('/')) target = '/$target';
    if (target.length > 1 && target.endsWith('/')) {
      target = target.substring(0, target.length - 1);
    }
    if (target != state.path) await _load(target);
  }

  // Opportunistic listing for the path-bar autocomplete. A folder that cannot
  // be read just yields no suggestions, so the failure is swallowed quietly
  // rather than logged on every keystroke into an inaccessible path.
  Future<List<RemoteFile>> listFolder(String path) async {
    final session = _session;
    if (session == null) return const [];
    try {
      final entries = await session.list(path);
      return [
        for (final e in entries)
          if (e.isDirectory) e,
      ];
    } catch (_) {
      return const [];
    }
  }

  void toggleHidden() {
    final value = !state.showHidden;
    emit(state.copyWith(showHidden: value));
    _settings.updateSftpShowHidden(value);
  }

  void toggleSearch() {
    final on = !state.searching;
    emit(state.copyWith(searching: on, searchQuery: on ? state.searchQuery : ''));
  }

  void setSearch(String query) => emit(state.copyWith(searchQuery: query));

  void enterSelection() => emit(state.copyWith(selecting: true));

  void exitSelection() =>
      emit(state.copyWith(selecting: false, selected: const <String>{}));

  void toggleSelected(String path) {
    final next = Set<String>.of(state.selected);
    if (!next.remove(path)) next.add(path);
    emit(state.copyWith(selected: next));
  }

  void selectAllVisible() => emit(
    state.copyWith(selected: {for (final e in state.visibleEntries) e.path}),
  );

  List<RemoteFile> _selectedEntries() => [
    for (final e in state.entries)
      if (state.selected.contains(e.path)) e,
  ];

  // Queues every selected item; the queue drains them in order and shows one
  // summary at the end.
  void downloadSelected() {
    final targets = _selectedEntries();
    exitSelection();
    for (final file in targets) {
      download(file);
    }
  }

  Future<void> deleteSelected() {
    final targets = _selectedEntries();
    exitSelection();
    return _mutate(() async {
      for (final file in targets) {
        await _session!.delete(file);
      }
    });
  }

  void toggleGridView() {
    final value = !state.gridView;
    emit(state.copyWith(gridView: value));
    _settings.updateSftpGridView(value);
  }

  void toggleReadOnly() {
    final value = !state.readOnly;
    emit(state.copyWith(readOnly: value));
    _settings.updateSftpReadOnly(value);
  }

  // Every write passes through here, whichever path reaches it.
  bool _denied() {
    if (!state.readOnly) return false;
    emit(
      state.copyWith(
        errorMessage: "Read-only mode is on. Turn it off to make changes.",
      ),
    );
    return true;
  }

  void clearMessages() => emit(state.copyWith(clearMessages: true));

  Future<void> createDirectory(String name) =>
      _mutate(() => _session!.makeDirectory(RemotePath.join(state.path, name)));

  Future<void> rename(RemoteFile file, String newName) => _mutate(
    () => _session!.rename(file.path, RemotePath.join(state.path, newName)),
  );

  Future<void> changePermissions(RemoteFile file, int permissions) =>
      _mutate(() => _session!.setPermissions(file.path, permissions));

  Future<({String owner, String group})> ownerNames(RemoteFile file) async {
    final session = _session;
    if (session == null) {
      return (
        owner: file.uid?.toString() ?? "unknown",
        group: file.gid?.toString() ?? "unknown",
      );
    }
    return session.ownerNames(file);
  }

  Future<({Map<int, String> users, Map<int, String> groups})>
  ownerOptions() async {
    final session = _session;
    if (session == null) {
      return (users: const <int, String>{}, groups: const <int, String>{});
    }
    return session.ownerOptions();
  }

  Future<void> changeOwner(RemoteFile file, {int? uid, int? gid}) =>
      _mutate(() => _session!.setOwner(file.path, uid: uid, gid: gid));

  Future<void> delete(RemoteFile file) => _mutate(() => _session!.delete(file));

  Future<void> upload({
    required Future<bool> Function(List<String> names) confirmOverwrite,
  }) async {
    if (_denied() || _session == null) return;
    final folder = state.path;
    final picked = await FilePicker.pickFile(dialogTitle: "Upload to $folder");
    final path = picked?.path;
    if (path == null) return;
    await uploadPaths(
      [path],
      folder: folder,
      confirmOverwrite: confirmOverwrite,
    );
  }

  Future<void> uploadFolder({
    required Future<bool> Function(List<String> names) confirmOverwrite,
  }) async {
    if (_denied() || _session == null) return;
    final folder = state.path;
    final path = await FilePicker.getDirectoryPath(
      dialogTitle: "Upload folder to $folder",
    );
    if (path == null) return;
    await uploadPaths(
      [path],
      folder: folder,
      confirmOverwrite: confirmOverwrite,
    );
  }

  Future<void> uploadPaths(
    List<String> paths, {
    String? folder,
    required Future<bool> Function(List<String> names) confirmOverwrite,
  }) async {
    if (isClosed || paths.isEmpty || _denied()) return;
    final target = folder ?? state.path;
    try {
      final session = await _liveSession();
      if (session == null) return;
      final names = [for (final path in paths) _localName(path)];
      final exists = await Future.wait([
        for (final name in names) session.exists(RemotePath.join(target, name)),
      ]);
      final taken = [
        for (final (index, name) in names.indexed)
          if (exists[index]) name,
      ];
      if (isClosed) return;
      if (taken.isNotEmpty && !await confirmOverwrite(taken)) return;
      for (final path in paths) {
        if (isClosed) return;
        if (await FileSystemEntity.isDirectory(path)) {
          _enqueueFolder(path, target);
        } else {
          _enqueueFile(path, target, await File(path).length());
        }
      }
    } on SshConnectionException catch (e) {
      if (!isClosed) emit(state.copyWith(errorMessage: e.message));
    } on FileSystemException catch (e, st) {
      appLog("Could not read a file to upload", e, st);
      if (!isClosed) {
        emit(
          state.copyWith(
            errorMessage: "Could not read ${_localName(e.path ?? 'the file')}.",
          ),
        );
      }
    }
  }

  void _enqueueFile(String localPath, String folder, int size) {
    final name = _localName(localPath);
    final remotePath = RemotePath.join(folder, name);
    final id = _nextJobId++;
    // First try truncates and starts fresh; a resume continues from whatever
    // already landed on the server.
    var started = false;
    _enqueue(
      QueuedTransfer(id: id, name: name, isUpload: true),
      () => _runResumable(
        id: id,
        name: name,
        isUpload: true,
        total: size,
        offset: () async {
          if (!started) return 0;
          final s = _transfers;
          if (s == null) return 0;
          try {
            return await s.fileSize(remotePath);
          } catch (_) {
            return 0;
          }
        },
        attempt: (from) async {
          await _transfers!.upload(
            localPath,
            remotePath,
            resumeFrom: from,
            onProgress: (bytes) {
              started = true;
              _tick(bytes, size);
            },
          );
          return null;
        },
        discard: () async {
          if (!started) return;
          try {
            await _session?.deletePath(remotePath);
          } catch (_) {}
        },
        onDone: () => refresh(),
      ),
    );
  }

  void _enqueueFolder(String localPath, String folder) {
    final name = _localName(localPath);
    final remotePath = RemotePath.join(folder, name);
    // Size is unknown up front, so the bar shows an indeterminate transfer.
    _enqueue(
      QueuedTransfer(id: _nextJobId++, name: name, isUpload: true),
      () => _runOnceAndTally(
        name,
        isUpload: true,
        total: 0,
        action: () async {
          await _transfers!.uploadDirectory(
            localPath,
            folder,
            onProgress: (bytes) => _tick(bytes, 0),
          );
          return "Uploaded to $remotePath";
        },
        onDone: () => refresh(),
      ),
    );
  }

  String _localName(String path) {
    final trimmed = path.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
    return trimmed.substring(trimmed.lastIndexOf('/') + 1);
  }

  void cancelTransfer() {
    if (state.transfer == null) return;
    // Also drops a transfer that is between retries, waiting to resume.
    _abortRetries = true;
    final retry = _retryStop;
    if (retry != null && !retry.isCompleted) retry.complete();
    _transfers?.cancelTransfer();
  }

  // Pauses the active transfer if it can resume; the job registers itself as
  // paused once it stops.
  void pauseActiveTransfer() {
    if (state.transfer?.pausable != true) return;
    _transfers?.pauseTransfer();
  }

  void _registerPaused(
    int id,
    String name, {
    required bool isUpload,
    required int done,
    required int total,
    required Future<void> Function() resume,
    required Future<void> Function() discard,
  }) {
    if (isClosed) return;
    _resumers[id] = _PausedJob(resume, discard);
    emit(
      state.copyWith(
        paused: [
          ...state.paused,
          PausedTransfer(
            id: id,
            name: name,
            isUpload: isUpload,
            bytesDone: done,
            total: total,
          ),
        ],
      ),
    );
  }

  // Puts a paused transfer back on the queue to continue where it stopped.
  void resume(int id) {
    final job = _resumers.remove(id);
    if (job == null) return;
    final item = state.paused.where((p) => p.id == id).toList();
    if (item.isEmpty) return;
    emit(state.copyWith(paused: [for (final p in state.paused) if (p.id != id) p]));
    _queue.add(
      _QueuedJob(
        QueuedTransfer(id: id, name: item.first.name, isUpload: item.first.isUpload),
        job.resume,
      ),
    );
    _syncQueue();
    _drain();
  }

  // Drops a paused transfer and removes the partial it left behind.
  void cancelPaused(int id) {
    final job = _resumers.remove(id);
    emit(state.copyWith(paused: [for (final p in state.paused) if (p.id != id) p]));
    job?.discard();
  }

  Future<int> _localSize(String path) async {
    try {
      final file = File(path);
      return await file.exists() ? await file.length() : 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _deleteLocalQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  // The browsing session, reopened if its connection dropped.
  Future<SftpSession?> _liveSession() async {
    final current = _session;
    if (current == null || current.isAlive) return current;
    await (_reopening ??= _reopenSession(
      current,
    ).whenComplete(() => _reopening = null));
    return _session;
  }

  Future<void> _reopenSession(SftpSession old) async {
    final fresh = await _openSession(server);
    if (_disposing || isClosed || _session != old) {
      await fresh.close();
      return;
    }
    _session = fresh;
    await old.close();
  }

  // Quiet on failure: the transfer reports [_transferError] or tries again.
  // Shared, so a stopped transfer's attempt cannot replace the next one's.
  Future<void> _openTransfers() => _openingTransfers ??= _replaceTransfers()
      .whenComplete(() => _openingTransfers = null);

  Future<void> _replaceTransfers() async {
    _signInCancelled = false;
    _transferError = null;
    if (isClosed) return;
    final old = _transfers;
    try {
      final fresh = await _openSession(server, dedicated: true);
      if (_disposing || isClosed) {
        await fresh.close();
        return;
      }
      _transfers = fresh;
      await old?.close();
    } on SshConnectionException catch (e) {
      _signInCancelled = e is SshSignInCancelled;
      _transferError = e.message;
    } catch (e, st) {
      appLog("Open transfer session failed", e, st);
      _transferError = "Could not open a connection for the transfer.";
    }
  }

  // Waits and reconnects, widening the gap each try, so a flaky link is not
  // hammered. Returns false if the user stopped meanwhile.
  Future<bool> _reconnectForRetry(
    String name, {
    required bool isUpload,
    required int done,
    required int total,
    required int tries,
  }) => _connectTransfers(
    name,
    isUpload: isUpload,
    done: done,
    total: total,
    detail: "Reconnecting, will resume...",
    after: Duration(seconds: (1 << tries).clamp(2, 8)),
  );

  // Returns false if the user stopped it.
  Future<bool> _connectTransfers(
    String name, {
    required bool isUpload,
    required String detail,
    int done = 0,
    int total = 0,
    Duration after = Duration.zero,
  }) async {
    if (isClosed || _consumeAbort()) return false;
    emit(
      state.copyWith(
        transfer: SftpTransfer(
          name: name,
          isUpload: isUpload,
          transferred: done,
          total: total,
          startedAt: DateTime.now(),
          detail: detail,
        ),
      ),
    );
    final stop = _retryStop = Completer<void>();
    Future<void> reconnect() async {
      await Future.delayed(after);
      if (!stop.isCompleted) await _openTransfers();
    }

    await Future.any([reconnect(), stop.future]);
    _retryStop = null;
    if (!isClosed) emit(state.copyWith(clearTransfer: true));
    return !isClosed && !_consumeAbort();
  }

  // Runs a single-file transfer that reconnects and resumes from its partial
  // when the connection drops, and falls back to a manual
  // resume after a few tries so nothing is lost. offset() returns the bytes
  // already done; attempt(from) runs one try from that offset.
  Future<void> _runResumable({
    required int id,
    required String name,
    required bool isUpload,
    required int total,
    required Future<int> Function() offset,
    required Future<String?> Function(int from) attempt,
    required Future<void> Function() discard,
    Future<void> Function()? onDone,
  }) async {
    late final Future<void> Function() run;
    void park(int done) => _registerPaused(
      id,
      name,
      isUpload: isUpload,
      done: done,
      total: total,
      resume: run,
      discard: discard,
    );
    void giveUp(int done) {
      _doneFailed.add(name);
      park(done);
    }

    run = () async {
      _consumeAbort();
      var tries = 0;
      while (true) {
        if (isClosed) return;
        if (_transfers == null) {
          _lastNotice = null;
          _lastError = _transferError;
          giveUp(await offset());
          return;
        }
        final from = await offset();
        final outcome = await _runTransfer(
          name,
          isUpload: isUpload,
          total: total,
          pausable: true,
          action: () => attempt(from),
        );
        switch (outcome) {
          case _Outcome.done:
            _doneOk++;
            if (onDone != null && !isClosed) await onDone();
            return;
          case _Outcome.stopped:
            return;
          case _Outcome.paused:
            park(await offset());
            return;
          case _Outcome.failed:
            final done = await offset();
            if (done == 0) {
              _doneFailed.add(name);
              await discard();
              return;
            }
            giveUp(done);
            return;
          case _Outcome.disconnected:
            tries++;
            if (tries >= _maxTransferTries) {
              giveUp(await offset());
              return;
            }
            if (!await _reconnectForRetry(name,
                isUpload: isUpload, done: from, total: total, tries: tries)) {
              if (isClosed) return;
              _lastNotice = "Transfer stopped.";
              _lastError = null;
              await discard().timeout(_discardTimeout, onTimeout: () {});
              return;
            }
            if (_signInCancelled) {
              giveUp(await offset());
              return;
            }
        }
      }
    };

    await run();
  }

  // Transfers run one at a time: new ones queue behind the active one and the
  // queue drains on its own. Results are collected and summarised once the
  // queue empties, rather than toasted per item.
  final List<_QueuedJob> _queue = [];
  int _nextJobId = 0;
  bool _draining = false;
  int _doneOk = 0;
  final _doneFailed = <String>[];
  String? _lastNotice;
  String? _lastError;
  // Paused transfers, keyed by id, with the work to resume or discard them.
  final Map<int, _PausedJob> _resumers = {};

  // A single-file transfer whose connection dropped resumes from its partial
  // this many times before giving up.
  static const _maxTransferTries = 5;
  static const _discardTimeout = Duration(seconds: 3);
  // Set by Stop so a transfer waiting to retry gives up at once.
  bool _abortRetries = false;
  Completer<void>? _retryStop;
  Future<void>? _reopening;
  Future<void>? _openingTransfers;
  String? _transferError;
  bool _signInCancelled = false;

  bool _consumeAbort() {
    if (_abortRetries) {
      _abortRetries = false;
      return true;
    }
    return false;
  }

  void _enqueue(QueuedTransfer info, Future<void> Function() run) {
    _queue.add(_QueuedJob(info, run));
    _syncQueue();
    _drain();
  }

  void _syncQueue() {
    if (!isClosed) {
      emit(state.copyWith(queue: [for (final j in _queue) j.info]));
    }
  }

  // Runs queued jobs in order until the queue empties, then shows one summary
  // for the whole run. Each job recovers from its own failures.
  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    try {
      while (!isClosed && _queue.isNotEmpty) {
        final job = _queue.removeAt(0);
        _syncQueue();
        try {
          if (_transfers?.isAlive != true) {
            _consumeAbort();
            final connected = await _connectTransfers(
              job.info.name,
              isUpload: job.info.isUpload,
              detail: "Connecting...",
            );
            if (!connected || _signInCancelled) {
              if (_signInCancelled) clearQueue();
              _lastNotice = "Transfer stopped.";
              _lastError = null;
              continue;
            }
          }
          await job.run();
        } catch (e, st) {
          appLog("Transfer job failed", e, st);
          _doneFailed.add(job.info.name);
          _lastError = "The transfer could not be completed.";
        }
      }
    } finally {
      _draining = false;
    }
    if (isClosed) return;
    _emitQueueResult();
    _doneOk = 0;
    _doneFailed.clear();
    _lastNotice = null;
    _lastError = null;
  }

  void _emitQueueResult() {
    final failed = _doneFailed;
    final reported = _doneOk + failed.length;
    String? notice;
    String? error;
    if (reported <= 1) {
      // A lone transfer keeps its own detailed message.
      notice = _lastNotice;
      error = _lastError;
    } else {
      notice = _doneOk > 0
          ? "Finished $_doneOk ${_doneOk == 1 ? 'transfer' : 'transfers'}"
          : null;
      error = failed.isEmpty
          ? null
          : (failed.length <= 3
                ? "failed: ${failed.join(', ')}"
                : "${failed.length} failed");
    }
    emit(state.copyWith(noticeMessage: notice, errorMessage: error));
  }

  // Runs a non-resumable transfer (a folder) once and tallies its result for
  // the queue summary.
  Future<void> _runOnceAndTally(
    String name, {
    required bool isUpload,
    required int total,
    required Future<String?> Function() action,
    Future<void> Function()? onDone,
  }) async {
    final outcome = await _runTransfer(
      name,
      isUpload: isUpload,
      total: total,
      action: action,
    );
    if (outcome == _Outcome.done) {
      _doneOk++;
      if (onDone != null && !isClosed) await onDone();
    } else if (outcome == _Outcome.failed || outcome == _Outcome.disconnected) {
      _doneFailed.add(name);
    }
  }

  void removeQueued(int id) {
    _queue.removeWhere((j) => j.info.id == id);
    _syncQueue();
  }

  void clearQueue() {
    if (_queue.isEmpty) return;
    _queue.clear();
    _syncQueue();
  }

  // Runs one transfer, driving the active-transfer bar and recording the result
  // for the queue summary. Only the drain loop calls this. The active slot is
  // always freed, so a failure cannot strand the queue.
  Future<_Outcome> _runTransfer(
    String name, {
    required bool isUpload,
    required int total,
    bool pausable = false,
    required Future<String?> Function() action,
  }) async {
    _startTransfer(name, isUpload: isUpload, total: total, pausable: pausable);
    final startedAt = DateTime.now();
    String? notice;
    String? error;
    var outcome = _Outcome.failed;
    try {
      notice = await action();
      if (notice != null) {
        notice =
            "$notice in ${formatElapsed(DateTime.now().difference(startedAt))}";
      }
      outcome = _Outcome.done;
    } on SftpPaused {
      outcome = _Outcome.paused;
    } on SftpCancelled {
      outcome = _Outcome.stopped;
      notice = "Transfer stopped.";
    } on SftpRequestException catch (e) {
      error = e.message;
    } on SshConnectionException catch (e) {
      outcome = _Outcome.disconnected;
      error = e.message;
    } catch (e) {
      if (_transfers == null) error = _transferError;
      appLog("Transfer failed", e);
      error ??= "The transfer could not be completed.";
    }
    // The job that owns this transfer tallies the final result after any
    // retries; here only the last message is kept and the slot is freed.
    if (!isClosed) {
      _lastNotice = notice;
      _lastError = error;
      emit(state.copyWith(clearTransfer: true));
    }
    return outcome;
  }

  void download(RemoteFile file) {
    if (_session == null) return;
    final id = _nextJobId++;
    final info = QueuedTransfer(id: id, name: file.name, isUpload: false);
    if (file.isDirectory) {
      _enqueue(info, () async {
        await _downloadFolder(file);
      });
    } else {
      _enqueue(info, _fileDownloadJob(id, file));
    }
  }

  // A resumable single-file download. The local path is resolved once and
  // reused, so a resume appends to the same partial; the offset is read back
  // from the partial's size each try.
  Future<void> Function() _fileDownloadJob(int id, RemoteFile file) {
    String? localPath;
    Future<String> path() async =>
        localPath ??= _unusedPath(await _downloadRoot(), file.name);
    return () => _runResumable(
      id: id,
      name: file.name,
      isUpload: false,
      total: file.size,
      offset: () async {
        try {
          return await _localSize(await path());
        } catch (_) {
          return 0;
        }
      },
      attempt: (from) async {
        final target = await path();
        await _transfers!.download(
          file,
          target,
          resumeFrom: from,
          onProgress: (bytes) => _tick(bytes, file.size),
        );
        return "Saved to $target";
      },
      discard: () async {
        final partial = localPath;
        if (partial != null) await _deleteLocalQuietly(partial);
      },
    );
  }

  // Reads only, so read-only mode still allows it.
  Future<void> _downloadFolder(RemoteFile folder) async {
    final String destination;
    try {
      destination = _unusedPath(await _downloadRoot(), folder.name);
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(errorMessage: "Could not prepare the download."));
      }
      return;
    }
    if (isClosed) return;

    // Size is unknown until the walk ends.
    await _runOnceAndTally(
      folder.name,
      isUpload: false,
      total: 0,
      action: () async {
        final skipped = await _transfers!.downloadDirectory(
          folder,
          destination,
          onProgress: (files, bytes, name) => _tickFolder(files, bytes, name),
        );
        final skippedNote = skipped == 0 ? "" : ", $skipped skipped";
        return "Saved to $destination$skippedNote";
      },
    );
  }

  // The folder from settings, or the platform default if unset or gone.
  Future<String> _downloadRoot() async {
    final chosen = _settings.state.settings.downloadDirectory;
    if (chosen != null) {
      final directory = Directory(chosen);
      if (await directory.exists()) return chosen;
    }
    final fallback = await _defaultDownloadDir();
    await fallback.create(recursive: true);
    return fallback.path;
  }

  Future<Directory> _defaultDownloadDir() async {
    if (Platform.isAndroid) {
      return await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
    }
    if (Platform.isIOS) {
      return getApplicationDocumentsDirectory();
    }
    return await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
  }

  void _tickFolder(int files, int bytes, String name) {
    if (isClosed || state.transfer == null) return;
    final now = DateTime.now();
    if (now.difference(_lastTick) < _progressInterval) return;
    _lastTick = now;
    emit(
      state.copyWith(
        transfer: state.transfer!.copyWith(
          transferred: bytes,
          detail: "$files files  ·  $name",
        ),
      ),
    );
  }

  // Nothing prompts for a location, so avoid replacing an earlier download.
  String _unusedPath(String directory, String name) {
    // A server-supplied name that is not a plain file name could escape the
    // download folder, so refuse it rather than write outside it.
    if (!RemotePath.isSafeLocalSegment(name)) {
      throw ArgumentError.value(name, 'name', 'unsafe download name');
    }
    final dot = name.lastIndexOf('.');
    final stem = dot <= 0 ? name : name.substring(0, dot);
    final extension = dot <= 0 ? "" : name.substring(dot);
    var path = "$directory/$name";
    for (
      var n = 1;
      FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;
      n++
    ) {
      path = "$directory/$stem ($n)$extension";
    }
    return path;
  }

  Future<void> _load(String path) async {
    if (_session == null) return;
    _loadingPath = path;
    // Listing a folder is a round trip, so the bar has to say something is
    // happening. Connecting already has a screen of its own.
    if (state.status == SftpStatus.ready) emit(state.copyWith(busy: true));
    try {
      final session = await _liveSession();
      if (session == null) return;
      final entries = await session.list(path);
      // A newer folder was opened while this one was still loading.
      if (isClosed || _loadingPath != path) return;
      // Moving to another folder drops the search; a refresh keeps it.
      final navigated = path != state.path;
      emit(
        state.copyWith(
          status: SftpStatus.ready,
          path: path,
          entries: entries,
          busy: false,
          clearMessages: true,
          searching: navigated ? false : null,
          searchQuery: navigated ? '' : null,
          selecting: navigated ? false : null,
          selected: navigated ? const <String>{} : null,
        ),
      );
    } on SshConnectionException catch (e) {
      if (isClosed || _loadingPath != path) return;
      // The current listing stays on screen; only say why the move failed.
      if (state.status == SftpStatus.ready) {
        emit(state.copyWith(errorMessage: e.message, busy: false));
      } else {
        _fail(e.message);
      }
    } catch (e) {
      appLog("Could not list $path", e);
      if (isClosed || _loadingPath != path) return;
      if (state.status == SftpStatus.ready) {
        emit(
          state.copyWith(
            errorMessage: "Could not open that folder.",
            busy: false,
          ),
        );
      } else {
        _fail("Could not open that folder.");
      }
    }
  }

  Future<void> _mutate(Future<void> Function() action) async {
    if (_denied() || _session == null) return;
    emit(state.copyWith(busy: true));
    try {
      await _liveSession();
      await action();
      await refresh();
    } on SshConnectionException catch (e) {
      if (!isClosed) emit(state.copyWith(errorMessage: e.message, busy: false));
    }
  }

  void _startTransfer(
    String name, {
    required bool isUpload,
    required int total,
    bool pausable = false,
  }) {
    _lastTick = DateTime.fromMillisecondsSinceEpoch(0);
    emit(
      state.copyWith(
        transfer: SftpTransfer(
          name: name,
          isUpload: isUpload,
          transferred: 0,
          total: total,
          startedAt: DateTime.now(),
          pausable: pausable,
        ),
      ),
    );
  }

  void _tick(int bytes, int total) {
    if (isClosed || state.transfer == null) return;
    final now = DateTime.now();
    final finished = total > 0 && bytes >= total;
    if (!finished && now.difference(_lastTick) < _progressInterval) return;
    _lastTick = now;
    emit(
      state.copyWith(transfer: state.transfer!.copyWith(transferred: bytes)),
    );
  }

  void _fail(String message) {
    if (isClosed) return;
    emit(
      _initial(
        _settings,
      ).copyWith(status: SftpStatus.failure, errorMessage: message),
    );
  }

  @override
  Future<void> close() async {
    _disposing = true;
    await _session?.close();
    await _transfers?.close();
    return super.close();
  }
}

// A queued transfer: its display info plus the work that runs it.
class _QueuedJob {
  final QueuedTransfer info;
  final Future<void> Function() run;
  const _QueuedJob(this.info, this.run);
}

// How a single transfer attempt ended. A disconnect is a failure that warrants
// reconnecting and trying again; a plain failure would only fail the same way.
enum _Outcome { done, failed, disconnected, stopped, paused }

// A paused transfer: the work to continue it, or to clean up its partial.
class _PausedJob {
  final Future<void> Function() resume;
  final Future<void> Function() discard;
  const _PausedJob(this.resume, this.discard);
}
