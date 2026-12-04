import 'dart:ui';

import 'package:flutter/material.dart';

/// Một mục điều hướng trên thanh [MethusFloatingNavBar].
class MethusNavItem {
  const MethusNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Thanh điều hướng dưới cùng dạng viên thuốc nổi (floating pill) nền kính mờ
/// hơi trong suốt (`BackdropFilter`) dùng chung cho cả Giảng viên và Sinh viên.
class MethusFloatingNavBar extends StatelessWidget {
  const MethusFloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<MethusNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const _forestGreen = Color(0xFF1B3B2E);
  static const _activePill = Color(0xFFDBEDDB);
  static const _inactiveColor = Color(0xFF6B7280);
  static const _borderColor = Color(0xFFD5DDD8);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: _borderColor.withValues(alpha: 0.85),
                        width: 1,
                      ),
                    ),
                    child: SizedBox(
                      height: 64,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        child: Row(
                          children: List.generate(items.length, (index) {
                            final item = items[index];
                            final selected = index == selectedIndex;
                            return Expanded(
                              child: Material(
                                type: MaterialType.transparency,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(26),
                                  onTap: () => onDestinationSelected(index),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOutCubic,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? _activePill.withValues(alpha: 0.9)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(26),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          selected
                                              ? item.selectedIcon
                                              : item.icon,
                                          size: 21,
                                          color: selected
                                              ? _forestGreen
                                              : _inactiveColor,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: selected
                                                ? _forestGreen
                                                : _inactiveColor,
                                            height: 1.1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
