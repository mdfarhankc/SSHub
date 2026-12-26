import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import 'package:sshub/features/ssh/data/datasources/ssh_connection_pool.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_connection_repository.dart';

class SshConnectionRepositoryImpl implements SshConnectionRepository {
  final SshConnectionPool _pool;
  const SshConnectionRepositoryImpl(this._pool);

  @override
  Future<SshSessionHandle> connect(SshServer server) async {
    final (session, lease) = await _pool.open(
      server,
      (client) => client.shell(pty: const SSHPtyConfig(width: 80, height: 25)),
    );
    return _DartSshSessionHandle(lease, session);
  }

  @override
  Future<RemoteCommands> openCommands(SshServer server) async =>
      _PooledCommands(_pool, server, await _pool.acquire(server));
}

class _PooledCommands implements RemoteCommands {
  final SshConnectionPool _pool;
  final SshServer _server;
  SshLease _lease;
  Future<void>? _running;
  bool _closed = false;

  _PooledCommands(this._pool, this._server, this._lease);

  @override
  bool get isAlive => _lease.isAlive;

  @override
  Future<String> run(String command, {required Duration timeout}) async {
    // A command that never ends keeps its channel, so another is not stacked
    // on top of it.
    if (_running != null) throw TimeoutException("Still running", timeout);
    final output = _execute(command);
    _running = output
        .then<void>((_) {}, onError: (_) {})
        .whenComplete(() => _running = null);
    return output.timeout(timeout);
  }

  Future<String> _execute(String command) async {
    Uint8List bytes;
    try {
      bytes = await _lease.client.run(command, stderr: false);
    } on SSHChannelOpenError {
      final separate = await _pool.separated(_server, _lease);
      if (separate == null) rethrow;
      _lease = separate;
      if (_closed) separate.release();
      bytes = await separate.client.run(command, stderr: false);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  @override
  void close() {
    _closed = true;
    _lease.release();
  }
}

class _DartSshSessionHandle implements SshSessionHandle {
  final SshLease _lease;
  final SSHSession _session;
  final _output = StreamController<String>();

  _DartSshSessionHandle(this._lease, this._session) {
    // session.done already drives the disconnect state, so end output quietly.
    _session.stdout
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(
          _output.add,
          onDone: _output.close,
          onError: (_) => _output.close(),
        );
    _session.stderr
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(_output.add, onError: (_) {});
  }

  @override
  Stream<String> get output => _output.stream;

  @override
  Future<void> get done => _session.done;

  @override
  bool get endedCleanly => _session.exitCode != null;

  @override
  void write(String data) => _session.write(utf8.encode(data));

  @override
  void resize(int width, int height, int pixelWidth, int pixelHeight) =>
      _session.resizeTerminal(width, height, pixelWidth, pixelHeight);

  @override
  Future<void> close() async {
    _session.close();
    _lease.release();
  }
}
