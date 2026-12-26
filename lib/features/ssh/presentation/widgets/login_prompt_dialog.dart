import 'package:material_ui/material_ui.dart';

import 'package:sshub/features/ssh/domain/services/login_prompter.dart';

class LoginPromptDialog extends StatefulWidget {
  final String serverLabel;
  final LoginChallenge challenge;

  const LoginPromptDialog({
    super.key,
    required this.serverLabel,
    required this.challenge,
  });

  @override
  State<LoginPromptDialog> createState() => _LoginPromptDialogState();
}

class _LoginPromptDialogState extends State<LoginPromptDialog> {
  late final _controllers = [
    for (final _ in widget.challenge.prompts) TextEditingController(),
  ];

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() =>
      Navigator.pop(context, [for (final c in _controllers) c.text]);

  String _labelFor(String prompt) {
    final text = prompt.trim().replaceFirst(RegExp(r'\s*:$'), '');
    return text.isEmpty ? "Response" : text;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompts = widget.challenge.prompts;
    final details = [
      widget.challenge.title.trim(),
      widget.challenge.instruction.trim(),
    ].where((text) => text.isNotEmpty).join("\n");

    return AlertDialog(
      title: Text("Sign in to ${widget.serverLabel}"),
      scrollable: true,
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              details.isEmpty ? "The server is asking for more." : details,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            for (final (index, prompt) in prompts.indexed) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _controllers[index],
                autofocus: index == 0,
                obscureText: !prompt.echo,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: index == prompts.length - 1
                    ? TextInputAction.done
                    : TextInputAction.next,
                decoration: InputDecoration(labelText: _labelFor(prompt.text)),
                onSubmitted: index == prompts.length - 1
                    ? (_) => _submit()
                    : null,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        FilledButton(onPressed: _submit, child: const Text("Sign in")),
      ],
    );
  }
}
