import 'package:material_ui/material_ui.dart';

class BrandTitle extends StatelessWidget {
  final TextStyle? style;
  const BrandTitle({super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: "SSH"),
          TextSpan(
            text: "ub",
            style: TextStyle(color: theme.colorScheme.primary),
          ),
        ],
      ),
      style: (style ?? theme.textTheme.titleLarge)?.copyWith(
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurface,
      ),
    );
  }
}
