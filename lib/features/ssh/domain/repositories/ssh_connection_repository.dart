import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';

class SshConnectionException implements Exception {
  final String message;
  const SshConnectionException(this.message);
}

class SshSignInCancelled extends SshConnectionException {
  const SshSignInCancelled() : super("Sign-in was cancelled.");
}

abstract interface class SshSessionHandle {
  Stream<String> get output;
  Future<void> get done;

  // True when the remote shell exited on its own (carries an exit code); false
  // when [done] completed because the link dropped. Only valid after [done].
  bool get endedCleanly;

  void write(String data);
  void resize(int width, int height, int pixelWidth, int pixelHeight);
  Future<void> close();
}

// Runs one-off commands and returns what they print.
abstract interface class RemoteCommands {
  bool get isAlive;

  Future<String> run(String command, {required Duration timeout});

  void close();
}

abstract interface class SshConnectionRepository {
  Future<SshSessionHandle> connect(SshServer server);

  Future<RemoteCommands> openCommands(SshServer server);
}
