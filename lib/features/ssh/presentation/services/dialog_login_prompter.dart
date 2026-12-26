import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/router/app_router.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/services/login_prompter.dart';
import 'package:sshub/features/ssh/presentation/widgets/login_prompt_dialog.dart';

class DialogLoginPrompter implements LoginPrompter {
  Future<void> _previous = Future.value();

  @override
  Future<List<String>?> ask(
    SshServer server,
    LoginChallenge challenge, {
    required Future<void> abandoned,
  }) {
    // One dialog at a time: tabs can ask at the same moment.
    final answer = _previous.then((_) => _show(server, challenge, abandoned));
    _previous = answer.then((_) {}, onError: (_) {});
    return answer;
  }

  Future<List<String>?> _show(
    SshServer server,
    LoginChallenge challenge,
    Future<void> abandoned,
  ) async {
    var gone = false;
    DialogRoute<List<String>>? route;
    abandoned.whenComplete(() {
      gone = true;
      final open = route;
      if (open != null && open.isActive) open.navigator?.removeRoute(open);
    });
    await Future<void>.delayed(Duration.zero);

    final navigator = AppRouter.navigatorKey.currentState;
    if (gone || navigator == null || !navigator.mounted) return null;
    return navigator.push(
      route = DialogRoute<List<String>>(
        context: navigator.context,
        barrierDismissible: false,
        builder: (_) =>
            LoginPromptDialog(serverLabel: server.label, challenge: challenge),
      ),
    );
  }
}
