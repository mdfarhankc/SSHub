import 'package:material_ui/material_ui.dart';

Future<bool> confirmOverwrite(BuildContext context, List<String> names) async {
  final one = names.length == 1;
  final shown = names.take(5).map((n) => '"$n"').join(", ");
  final rest = names.length - 5;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(one ? "Replace file?" : "Replace ${names.length} items?"),
      content: Text(
        "$shown${rest > 0 ? ' and $rest more' : ''} already "
        "${one ? 'exists' : 'exist'} here. Uploading replaces "
        "${one ? 'it' : 'them'}, and the ${one ? 'copy' : 'copies'} on the "
        "server cannot be recovered.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text("Cancel"),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(dialogContext).colorScheme.error,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(one ? "Replace" : "Replace all"),
        ),
      ],
    ),
  );
  return result ?? false;
}
