import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// AppBar trang con dùng chung theo phong cách Methus:
/// - Nút Back (`Icons.arrow_back_rounded`)
/// - Logo `m` + `Methus`
/// - Thông tin tiêu đề / phụ đề căn phải (hoặc widget tuỳ chỉnh như đồng hồ đếm ngược)
/// - Chuyển màu nền mượt `#F7F8F7` -> `#DBEDDB` khi cuộn.
class MethusSubpageAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const MethusSubpageAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.scrollProgress,
    this.onBack,
    this.trailingWidget,
    this.showBackButton = true,
  });

  final String title;
  final String? subtitle;
  final ValueListenable<double>? scrollProgress;
  final VoidCallback? onBack;
  final Widget? trailingWidget;
  final bool showBackButton;

  static const Color bgSurface = Color(0xFFF7F8F7);
  static const Color appBarTint = Color(0xFFDBEDDB);
  static const Color forestGreen = Color(0xFF1B3B2E);
  static const Color textPrimary = Color(0xFF111827);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color cardBorder = Color(0xFFE2E8E4);

  static const double barHeight = 68;

  @override
  Size get preferredSize => const Size.fromHeight(barHeight);

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      bottom: false,
      child: SizedBox(
        height: barHeight,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Padding(
              padding: EdgeInsets.fromLTRB(showBackButton ? 4 : 16, 8, 16, 8),
              child: Row(
                children: [
                  if (showBackButton) ...[
                    IconButton(
                      tooltip: 'Quay lại',
                      onPressed:
                          onBack ?? () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: textPrimary,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 2),
                  ],
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: forestGreen,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'm',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'serif',
                        height: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Methus',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: trailingWidget ??
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                color: textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                              ),
                            ),
                            if (subtitle != null &&
                                subtitle!.trim().isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  color: textMuted,
                                  fontSize: 12,
                                  height: 1.15,
                                ),
                              ),
                            ],
                          ],
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final listenable = scrollProgress;
    if (listenable == null) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          color: bgSurface,
          border: Border(bottom: BorderSide(color: cardBorder)),
        ),
        child: content,
      );
    }

    return ValueListenableBuilder<double>(
      valueListenable: listenable,
      child: content,
      builder: (context, progress, child) {
        final currentColor = Color.lerp(bgSurface, appBarTint, progress)!;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: currentColor,
            border: Border(
              bottom: BorderSide(
                color: cardBorder.withValues(alpha: progress),
              ),
            ),
          ),
          child: child,
        );
      },
    );
  }
}
