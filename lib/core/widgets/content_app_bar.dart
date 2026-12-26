import 'package:material_ui/material_ui.dart';

import 'package:sshub/core/theme/app_theme.dart';

// Lines the title up with the centred page content on wide windows.
class ContentAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  const ContentAppBar(this.title, {super.key});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    automaticallyImplyLeading: false,
    titleSpacing: 0,
    title: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppTheme.maxContentWidth),
        child: Row(
          children: [
            const SizedBox(width: 4),
            if (Navigator.canPop(context)) const BackButton(),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
