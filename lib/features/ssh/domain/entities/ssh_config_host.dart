import 'package:equatable/equatable.dart';

import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';

enum SshConfigKey { none, ready, encrypted, unreadable }

class SshConfigHost extends Equatable {
  final String alias;
  final String host;
  final int port;
  final String? username;
  final SshConfigKey key;
  final String keyName;
  final String privateKey;
  final bool needsJumpHost;

  const SshConfigHost({
    required this.alias,
    required this.host,
    this.port = 22,
    this.username,
    this.key = SshConfigKey.none,
    this.keyName = '',
    this.privateKey = '',
    this.needsJumpHost = false,
  });

  SshServer toServer({required String id, required String defaultUsername}) =>
      SshServer(
        id: id,
        label: alias,
        host: host,
        port: port,
        username: username ?? defaultUsername,
        authType: key == SshConfigKey.none ? AuthType.password : AuthType.key,
        privateKey: privateKey,
      );

  @override
  List<Object?> get props => [
    alias,
    host,
    port,
    username,
    key,
    keyName,
    privateKey,
    needsJumpHost,
  ];
}
