import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;

import 'package:sshub/core/logging/app_log.dart';
import 'package:sshub/core/update/update_service.dart';

part 'update_state.dart';

class UpdateCubit extends Cubit<UpdateState> {
  final UpdateService _service;
  http.Client? _client;

  UpdateCubit(this._service, {required bool autoDownload})
    : super(const UpdateIdle()) {
    if (autoDownload) checkInBackground();
  }

  bool get canInstall => _service.canInstall;

  bool _busy(UpdateState state) =>
      state is UpdateChecking || state is UpdateDownloading;

  Future<void> check() async {
    if (_busy(state)) return;
    emit(const UpdateChecking());
    UpdateState next;
    try {
      final info = await _service.check();
      next = info.updateAvailable
          ? UpdateAvailable(info)
          : UpdateLatest(info.currentVersion);
    } on UpdateException catch (e) {
      next = UpdateFailed(e.message);
    } catch (e, st) {
      appLog("Update check failed", e, st);
      next = const UpdateFailed("Could not check for updates.");
    }
    if (!isClosed) emit(next);
  }

  Future<void> checkInBackground() async {
    if (!canInstall || state is UpdateReady) return;
    await check();
    if (isClosed) return;
    if (state is UpdateFailed) {
      emit(const UpdateIdle());
    } else {
      await download();
    }
  }

  Future<void> download() async {
    final current = state;
    if (current is! UpdateAvailable || current.info.installer == null) return;
    final info = current.info;
    final client = _client = http.Client();
    bool active() => !isClosed && identical(_client, client);

    emit(UpdateDownloading(info, 0));
    var shown = 0;
    try {
      final file = await _service.download(
        info,
        client,
        onProgress: (progress) {
          final percent = (progress * 100).floor();
          if (!active() || percent == shown) return;
          shown = percent;
          emit(UpdateDownloading(info, progress));
        },
      );
      if (active()) emit(UpdateReady(info, file));
    } catch (e, st) {
      if (!active()) return;
      appLog("Update download failed", e, st);
      emit(
        UpdateAvailable(
          info,
          error: e is UpdateException
              ? e.message
              : "Could not download the update.",
        ),
      );
    } finally {
      client.close();
      if (identical(_client, client)) _client = null;
    }
  }

  void cancelDownload() {
    final current = state;
    if (current is! UpdateDownloading) return;
    final client = _client;
    _client = null;
    client?.close();
    emit(UpdateAvailable(current.info));
  }

  Future<void> install() async {
    final current = state;
    if (current is! UpdateReady) return;
    try {
      final started = await _service.launchInstaller(
        current.installer,
        current.info.installer!,
      );
      if (started) exit(0);
      if (isClosed) return;
      emit(
        UpdateReady(
          current.info,
          current.installer,
          error: "The update was not installed.",
        ),
      );
    } on UpdateException catch (e) {
      if (!isClosed) emit(UpdateAvailable(current.info, error: e.message));
    }
  }

  @override
  Future<void> close() {
    _client?.close();
    return super.close();
  }
}
