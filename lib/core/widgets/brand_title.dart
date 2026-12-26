import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/app_info.dart';

class BrandTitle extends StatelessWidget {
  final TextStyle? style;
  const BrandTitle({super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      AppInfo.name,
      style: (style ?? theme.textTheme.titleLarge)?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: theme.colorScheme.primary,
      ),
    );
  }
}
