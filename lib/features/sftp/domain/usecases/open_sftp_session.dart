import 'package:sshub/features/sftp/domain/repositories/sftp_repository.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';

class OpenSftpSession {
  final SftpRepository _sftpRepository;

  const OpenSftpSession(this._sftpRepository);

  Future<SftpSession> call(SshServer server, {bool dedicated = false}) =>
      _sftpRepository.connect(server, dedicated: dedicated);
}
