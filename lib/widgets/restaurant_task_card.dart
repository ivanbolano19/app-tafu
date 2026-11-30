// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class RestaurantTaskCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;

  const RestaurantTaskCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        leading: CircleAvatar(
          backgroundColor: TafuColors.savedBg,
          foregroundColor: TafuColors.green,
          child: Icon(icon),
        ),
        title: Text(title,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(description,
            style: text.bodySmall?.copyWith(color: TafuColors.muted)),
        trailing: const Icon(Icons.chevron_right, color: TafuColors.green),
      ),
    );
  }
}
