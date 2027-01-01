import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:sshub/features/forwarding/domain/repositories/port_forward_repository.dart';
import 'package:sshub/features/ssh/domain/entities/port_forward.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_connection_repository.dart';
import 'package:sshub/features/ssh/presentation/bloc/server_list_bloc.dart';

part 'port_forward_state.dart';

class PortForwardCubit extends Cubit<PortForwardState> {
  final PortForwardRepository _repository;
  final _runs = <String, _Run>{};
  late final StreamSubscription<ServerListState> _servers;

  static const _retryDelays = [2, 5, 10, 20, 30];

  PortForwardCubit(this._repository, ServerListBloc servers)
    : super(const PortForwardState()) {
    _servers = servers.stream.listen(_followServers);
  }

  void toggle(SshServer server, PortForward forward) =>
      _runs.containsKey(forward.id) ? stop(forward.id) : start(server, forward);

  void start(SshServer server, PortForward forward) {
    if (_runs.containsKey(forward.id)) return;
    final run = _Run(server, forward);
    _runs[forward.id] = run;
    _report(run, PortForwardPhase.starting);
    unawaited(_keepOpen(run));
  }

  void stop(String id) {
    _runs.remove(id)?.handle?.close().ignore();
    if (!isClosed) emit(PortForwardState({...state.statuses}..remove(id)));
  }

  Future<void> _keepOpen(_Run run) async {
    var failures = 0;
    while (_isCurrent(run)) {
      try {
        final handle = await _repository.open(
          run.server,
          run.forward,
          onConnectionFailed: (message) {
            if (_isCurrent(run)) _report(run, PortForwardPhase.on, message);
          },
        );
        if (!_isCurrent(run)) {
          handle.close().ignore();
          return;
        }
        run
          ..handle = handle
          ..opened = true;
        failures = 0;
        _report(run, PortForwardPhase.on);
        await handle.done;
        run.handle = null;
      } on SshConnectionException catch (e) {
        if (!_isCurrent(run)) return;
        final retry =
            run.opened &&
            failures < _retryDelays.length - 1 &&
            e is! SshSignInCancelled &&
            e is! LocalPortUnavailable;
        if (!retry) {
          _runs.remove(run.forward.id);
          _report(run, PortForwardPhase.off, e.message);
          return;
        }
        failures++;
      }
      if (!_isCurrent(run)) return;
      _report(run, PortForwardPhase.reconnecting);
      await Future<void>.delayed(Duration(seconds: _retryDelays[failures]));
    }
  }

  bool _isCurrent(_Run run) => !isClosed && _runs[run.forward.id] == run;

  void _report(_Run run, PortForwardPhase phase, [String? message]) => emit(
    PortForwardState({
      ...state.statuses,
      run.forward.id: PortForwardStatus(
        serverId: run.server.id,
        phase: phase,
        message: message,
      ),
    }),
  );

  void _followServers(ServerListState list) {
    if (list.status != ServerListStatus.success) return;
    final saved = {
      for (final server in list.servers)
        for (final forward in server.forwards) forward.id: (server, forward),
    };
    for (final id in state.statuses.keys.toList()) {
      final run = _runs[id];
      final current = saved[id];
      if (current == null) {
        stop(id);
      } else if (run != null && current.$2 != run.forward) {
        stop(id);
        start(current.$1, current.$2);
      }
    }
  }

  @override
  Future<void> close() async {
    await _servers.cancel();
    final handles = [for (final run in _runs.values) ?run.handle];
    _runs.clear();
    for (final handle in handles) {
      handle.close().ignore();
    }
    return super.close();
  }
}

class _Run {
  final SshServer server;
  final PortForward forward;
  OpenPortForward? handle;
  bool opened = false;
  _Run(this.server, this.forward);
}
