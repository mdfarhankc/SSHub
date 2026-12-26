import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/widgets/search_decoration.dart';

class SettingsSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;

  const SettingsSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
  });

  void _clear() {
    controller.clear();
    onChanged("");
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        if (controller.text.isNotEmpty)
          const SingleActivator(LogicalKeyboardKey.escape): _clear,
      },
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: (_) => onSubmitted(),
        textInputAction: TextInputAction.search,
        decoration: searchDecoration(
          context,
          hint: "Search settings",
          onClear: controller.text.isEmpty ? null : _clear,
        ),
      ),
    );
  }
}
