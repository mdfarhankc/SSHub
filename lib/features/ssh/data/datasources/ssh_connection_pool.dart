import 'package:dartssh2/dartssh2.dart';

import 'package:sshub/features/ssh/data/datasources/ssh_client_factory.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';

typedef _Login = (String, int, String, AuthType, String, String, String);

// One signed-in connection per server, shared by everything light enough to
// share it. The last user to release a connection closes it.
class SshConnectionPool {
  final SshClientFactory _clients;
  SshConnectionPool(this._clients);

  // OpenSSH allows ten channels per connection by default, and some users
  // briefly need a second one.
  static const _maxUsers = 6;
  static const _pingTimeout = Duration(seconds: 4);

  final _shared = <_Login, List<_Connection>>{};
  final _refusesSharing = <_Login>{};

  Future<SshLease> acquire(SshServer server) async {
    final login = _loginOf(server);
    if (_refusesSharing.contains(login)) return dedicated(server);

    final connections = _shared.putIfAbsent(login, () => []);
    var connection = connections.where((c) => c.users < _maxUsers).firstOrNull;
    if (connection == null) {
      connection = _Connection(_clients.authenticated(server));
      connections.add(connection);
      _forgetWhenDone(login, connection);
    }

    final reused = connection.users > 0;
    connection.users++;
    final SSHClient client;
    try {
      client = await connection.client;
    } catch (_) {
      connection.users--;
      rethrow;
    }
    final lease = SshLease._(
      client,
      connection,
      () => _drop(login, connection!),
    );
    if (!client.isClosed && (!reused || await _responds(client))) return lease;
    _remove(login, connection);
    lease.release();
    return acquire(server);
  }

  // A link that froze, such as after a network change, still looks open.
  Future<bool> _responds(SSHClient client) async {
    try {
      await client.ping().timeout(_pingTimeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<SshLease> dedicated(SshServer server) async {
    final client = await _clients.authenticated(server);
    return SshLease._(client, null, client.close);
  }

  // Opens a channel on the shared connection, or on a separate one when the
  // server will not allow another channel there.
  Future<(T, SshLease)> open<T>(
    SshServer server,
    Future<T> Function(SSHClient client) channel, {
    bool share = true,
  }) async {
    var lease = share ? await acquire(server) : await dedicated(server);
    while (true) {
      try {
        return (await channel(lease.client), lease);
      } on SSHChannelOpenError {
        final separate = await separated(server, lease);
        if (separate == null) rethrow;
        lease = separate;
      } catch (_) {
        lease.release();
        rethrow;
      }
    }
  }

  // Swaps a refused lease for a connection of its own. Null when it was not
  // being shared, so sharing cannot be what the server objected to.
  Future<SshLease?> separated(SshServer server, SshLease lease) async {
    final wasShared = lease.isShared;
    lease.release();
    if (!wasShared) return null;
    _refusesSharing.add(_loginOf(server));
    return dedicated(server);
  }

  Future<void> _forgetWhenDone(_Login login, _Connection connection) async {
    try {
      await (await connection.client).done;
    } catch (_) {
      // Whoever is waiting on the connection reports the failure.
    }
    _remove(login, connection);
  }

  Future<void> _drop(_Login login, _Connection connection) async {
    if (--connection.users > 0) return;
    _remove(login, connection);
    (await connection.client).close();
  }

  void _remove(_Login login, _Connection connection) {
    final connections = _shared[login];
    connections?.remove(connection);
    if (connections != null && connections.isEmpty) _shared.remove(login);
  }

  static _Login _loginOf(SshServer s) => (
    s.host,
    s.port,
    s.username,
    s.authType,
    s.password,
    s.privateKey,
    s.passphrase,
  );
}

class SshLease {
  final SSHClient client;
  final _Connection? _connection;
  final void Function() _onRelease;
  bool _released = false;

  SshLease._(this.client, this._connection, this._onRelease);

  bool get isAlive => !_released && !client.isClosed;

  bool get isShared => (_connection?.users ?? 1) > 1;

  void release() {
    if (_released) return;
    _released = true;
    _onRelease();
  }
}

class _Connection {
  final Future<SSHClient> client;
  int users = 0;
  _Connection(this.client);
}
