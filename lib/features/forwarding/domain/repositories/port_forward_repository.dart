import 'package:sshub/features/ssh/domain/entities/port_forward.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_connection_repository.dart';

class LocalPortUnavailable extends SshConnectionException {
  const LocalPortUnavailable(super.message);
}

abstract interface class OpenPortForward {
  Future<void> get done;

  Future<void> close();
}

abstract interface class PortForwardRepository {
  Future<OpenPortForward> open(
    SshServer server,
    PortForward forward, {
    required void Function(String message) onConnectionFailed,
  });
}
