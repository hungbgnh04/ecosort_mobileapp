import 'package:flutter/material.dart';

import '../config/app_theme.dart';

class EcoModuleTabBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const EcoModuleTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const _items = [
    (Icons.home_rounded, 'Trang chủ'),
    (Icons.menu_book_rounded, 'Hướng dẫn'),
    (Icons.map_rounded, 'Bản đồ'),
    (Icons.groups_rounded, 'Hội nhóm'),
    (Icons.workspace_premium_rounded, 'Điểm thưởng'),
    (Icons.person_rounded, 'Hồ sơ'),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: EcoTheme.background,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++) ...[
              ChoiceChip(
                selected: selectedIndex == i,
                onSelected: (_) => onSelected(i),
                showCheckmark: false,
                avatar: Icon(
                  _items[i].$1,
                  size: 17,
                  color: selectedIndex == i ? Colors.white : EcoTheme.muted,
                ),
                label: Text(_items[i].$2),
                labelStyle: TextStyle(
                  color: selectedIndex == i ? Colors.white : EcoTheme.muted,
                  fontWeight: FontWeight.w700,
                ),
                selectedColor: EcoTheme.primaryContainer,
                backgroundColor: EcoTheme.surface,
                side: BorderSide(
                  color: selectedIndex == i
                      ? EcoTheme.primaryContainer
                      : EcoTheme.outlineVariant,
                ),
              ),
              if (i != _items.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }
}
