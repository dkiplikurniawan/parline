import 'package:flutter/material.dart';

import 'package:parline/core/theme/tokens.dart';
import 'package:parline/core/ui.dart';
import 'package:parline/core/widgets/surfaces.dart';

/// Home-tab app bar title: avatar, "Welcome back" and the branch or the manager's name.
class ShellGreeting extends StatelessWidget {
  const ShellGreeting({required this.avatarName, required this.title, super.key});

  final String avatarName;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      InitialsAvatar(name: avatarName, size: 42),
      const SizedBox(width: Space.s3),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.welcomeBack,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium?.copyWith(color: AppColors.textSecondary),
            ),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleMedium,
            ),
          ],
        ),
      ),
    ],
  );
}

/// Large left-aligned title for the other tabs.
class ShellTitle extends StatelessWidget {
  const ShellTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Text(title, style: context.text.headlineSmall);
}
