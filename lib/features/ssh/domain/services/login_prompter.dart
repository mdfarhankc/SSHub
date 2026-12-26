import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';

class LoginPrompt {
  final String text;
  final bool echo;
  const LoginPrompt(this.text, {required this.echo});
}

class LoginChallenge {
  final String title;
  final String instruction;
  final List<LoginPrompt> prompts;
  const LoginChallenge({
    required this.title,
    required this.instruction,
    required this.prompts,
  });
}

abstract interface class LoginPrompter {
  // Null when the user cancels, or when [abandoned] completes first.
  Future<List<String>?> ask(
    SshServer server,
    LoginChallenge challenge, {
    required Future<void> abandoned,
  });
}
