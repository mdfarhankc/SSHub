import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

import 'package:sshub/core/logging/app_log.dart';
import 'package:sshub/features/forwarding/domain/repositories/port_forward_repository.dart';
import 'package:sshub/features/ssh/data/datasources/ssh_connection_pool.dart';
import 'package:sshub/features/ssh/domain/entities/port_forward.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_connection_repository.dart';

class PortForwardRepositoryImpl implements PortForwardRepository {
  final SshConnectionPool _pool;
  const PortForwardRepositoryImpl(this._pool);

  static const _administrativelyProhibited = 1;
  static const _accessDenied = {13, 10013};

  @override
  Future<OpenPortForward> open(
    SshServer server,
    PortForward forward, {
    required void Function(String message) onConnectionFailed,
  }) async {
    final port = forward.localPort;
    if (await _inUse(port)) throw _busy(port);
    final lease = await _pool.acquire(server);
    try {
      final opened = await lease.client.forwardLocalPort(
        forward.remoteHost,
        forward.remotePort,
        bindPort: port,
        onConnectionError: (error, stackTrace) {
          appLog("Forwarded connection failed", error, stackTrace);
          if (error is! SSHChannelOpenError) return;
          onConnectionFailed(
            error.code == _administrativelyProhibited
                ? "The server does not allow forwarding to "
                      "${forward.remoteAddress}."
                : "The server could not reach ${forward.remoteAddress}.",
          );
        },
      );
      return _LeasedForward(opened, lease);
    } on SocketException catch (e) {
      lease.release();
      throw _accessDenied.contains(e.osError?.errorCode)
          ? LocalPortUnavailable(
              "This computer does not let SSHub use port $port. Choose "
              "another one above 1024.",
            )
          : _busy(port);
    } catch (e, st) {
      lease.release();
      appLog("Could not start the forward", e, st);
      throw SshConnectionException("The connection to ${server.host} dropped.");
    }
  }

  static LocalPortUnavailable _busy(int port) => LocalPortUnavailable(
    "Port $port is already in use on this computer. Choose another one.",
  );

  // Windows can let two programs listen on the same port.
  Future<bool> _inUse(int port) async {
    final answers = await Future.wait([
      for (final address in [
        InternetAddress.loopbackIPv4,
        InternetAddress.loopbackIPv6,
      ])
        _answers(address, port),
    ]);
    return answers.contains(true);
  }

  Future<bool> _answers(InternetAddress address, int port) async {
    try {
      final socket = await Socket.connect(
        address,
        port,
        timeout: const Duration(milliseconds: 400),
      );
      socket.destroy();
      return true;
    } on SocketException {
      return false;
    }
  }
}

class _LeasedForward implements OpenPortForward {
  final SSHPortForward _forward;

  _LeasedForward(this._forward, SshLease lease) {
    _forward.done.whenComplete(lease.release).ignore();
  }

  @override
  Future<void> get done => _forward.done;

  @override
  Future<void> close() => _forward.close();
}
