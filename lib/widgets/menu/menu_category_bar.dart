import 'package:flutter/material.dart';

import '../../models/menu_category.dart';

/// Horizontal category chips for filtering menu items (waiter screen).
class MenuCategoryBar extends StatelessWidget {
  const MenuCategoryBar({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onCategorySelected,
  });

  final List<MenuCategory> categories;
  final String selectedCategoryId;
  final ValueChanged<String> onCategorySelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = category.id == selectedCategoryId;

          return FilterChip(
            label: Text(category.name),
            selected: isSelected,
            onSelected: (_) => onCategorySelected(category.id),
            selectedColor: colorScheme.primaryContainer,
            checkmarkColor: colorScheme.onPrimaryContainer,
          );
        },
      ),
    );
  }
}
