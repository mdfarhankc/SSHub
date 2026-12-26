import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_connection_repository.dart';

class ConnectToServer {
  final SshConnectionRepository _connectionRepository;

  const ConnectToServer(this._connectionRepository);

  Future<SshSessionHandle> call(SshServer server) =>
      _connectionRepository.connect(server);
}
