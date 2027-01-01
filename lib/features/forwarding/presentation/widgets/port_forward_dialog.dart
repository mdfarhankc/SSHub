import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sshub/core/widgets/app_form_sheet.dart';
import 'package:sshub/core/widgets/blurred_bottom_sheet.dart';
import 'package:sshub/features/ssh/domain/entities/port_forward.dart';
import 'package:sshub/features/ssh/presentation/widgets/dialog_field.dart';
import 'package:uuid/uuid.dart';

class PortForwardDialog extends StatefulWidget {
  final PortForward? forward;
  const PortForwardDialog({super.key, this.forward});

  static Future<PortForward?> show(
    BuildContext context, {
    PortForward? forward,
  }) => showBlurredBottomSheet<PortForward>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => PortForwardDialog(forward: forward),
  );

  @override
  State<PortForwardDialog> createState() => _PortForwardDialogState();
}

class _PortForwardDialogState extends State<PortForwardDialog> {
  static const _presets = [
    ("PostgreSQL", 5432),
    ("MySQL", 3306),
    ("Redis", 6379),
    ("MongoDB", 27017),
    ("Web app", 8080),
  ];
  static const _localOffset = 10000;

  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.forward?.name);
  late final _host = TextEditingController(
    text: widget.forward?.remoteHost ?? "localhost",
  );
  late final _remotePort = TextEditingController(
    text: widget.forward?.remotePort.toString(),
  );
  late final _localPort = TextEditingController(
    text: widget.forward?.localPort.toString(),
  );

  bool get _isEditing => widget.forward != null;

  @override
  void dispose() {
    _name.dispose();
    _host.dispose();
    _remotePort.dispose();
    _localPort.dispose();
    super.dispose();
  }

  void _usePreset(String name, int port) {
    _name.text = name;
    _remotePort.text = "$port";
    _localPort.text = "${port + _localOffset}";
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final host = _host.text.trim();
    final remotePort = int.parse(_remotePort.text);
    final name = _name.text.trim();
    Navigator.pop(
      context,
      PortForward(
        id: widget.forward?.id ?? const Uuid().v7(),
        name: name.isEmpty ? "Port $remotePort" : name,
        localPort: int.parse(_localPort.text),
        remoteHost: host,
        remotePort: remotePort,
      ),
    );
  }

  String? _checkPort(String? value) {
    final port = int.tryParse(value ?? "");
    return port == null || port < 1 || port > 65535
        ? "Enter a port from 1 to 65535"
        : null;
  }

  Widget _portField(
    TextEditingController controller,
    String name,
    String hint, {
    VoidCallback? onSubmitted,
  }) => DialogField(
    controller: controller,
    name: name,
    hint: hint,
    icon: LucideIcons.hash,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    validator: _checkPort,
    textInputAction: onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    onSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppFormSheet(
      icon: LucideIcons.cable,
      title: _isEditing ? "Edit Port" : "Forward a Port",
      subtitle: "Reach a service on the server from this device",
      confirmLabel: _isEditing ? "Save" : "Add",
      onConfirm: _save,
      body: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_isEditing) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (name, port) in _presets)
                    ActionChip(
                      label: Text(name),
                      onPressed: () => _usePreset(name, port),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            DialogField(
              controller: _name,
              name: "Name",
              hint: "e.g. Production database",
              icon: LucideIcons.tag,
              required: false,
              autofocus: !_isEditing,
            ),
            const SizedBox(height: 12),
            DialogField(
              controller: _host,
              name: "Host",
              hint: "localhost",
              icon: LucideIcons.server,
            ),
            const SizedBox(height: 6),
            Text(
              "localhost means the server itself. Use another address for "
              "something only the server can reach.",
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            _portField(_remotePort, "Port on the server", "5432"),
            const SizedBox(height: 12),
            _portField(
              _localPort,
              "Port on this device",
              "15432",
              onSubmitted: _save,
            ),
          ],
        ),
      ),
    );
  }
}
