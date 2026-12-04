import 'dart:async';

import 'package:flutter/material.dart';

/// Điểm vào hệ thống (`/` · `/thi-thu`) thiết kế theo giao diện Methus:
/// - Thanh điều hướng trên: Logo Methus + nút Đăng nhập.
/// - Hero banner xanh đậm: "Ôn đúng chỗ hổng." + nút "Bắt đầu" & "Thi thử".
/// - Mục "Tính năng chính" (3 thẻ: Thi Tập trung, Năng lực lớp, Hỏi đáp duyệt).
/// - Mục "Đánh giá" (3 thẻ phản hồi từ sinh viên).
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  static const _bgSurface = Color(0xFFF7F8F7);
  static const _appBar = Color(0xFFDBEDDB);
  static const _forestGreen = Color(0xFF1B3B2E);
  static const _limeAccent = Color(0xFFD4F077);
  static const _textPrimary = Color(0xFF111827);
  static const _textMuted = Color(0xFF6B7280);
  static const _cardBorder = Color(0xFFE2E8E4);

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  static const _scrollTransitionDistance = 80.0;
  static const _forestGreen = LandingScreen._forestGreen;
  static const _limeAccent = LandingScreen._limeAccent;
  static const _textPrimary = LandingScreen._textPrimary;
  static const _textMuted = LandingScreen._textMuted;
  static const _cardBorder = LandingScreen._cardBorder;

  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0.0);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final t = (_scrollController.offset / _scrollTransitionDistance).clamp(
      0.0,
      1.0,
    );
    if ((t - _scrollProgress.value).abs() > 0.005 || t == 0.0 || t == 1.0) {
      _scrollProgress.value = t;
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _scrollProgress.dispose();
    super.dispose();
  }

  void _openQuickTrial(BuildContext context) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const _QuickTrialSheet(),
      ),
    );
  }

  void _goToLogin(BuildContext context) {
    unawaited(Navigator.of(context).pushNamed('/dang-nhap'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildTopHeader(context),
      backgroundColor: LandingScreen._bgSurface,
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroBanner(context),
                    const SizedBox(height: 28),
                    _buildFeaturesSection(context),
                    const SizedBox(height: 28),
                    _buildTestimonialsSection(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildTopHeader(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return PreferredSize(
      preferredSize: Size.fromHeight(68 + topInset),
      child: ValueListenableBuilder<double>(
        valueListenable: _scrollProgress,
        builder: (context, progress, child) {
          final currentColor = Color.lerp(
            LandingScreen._bgSurface,
            LandingScreen._appBar,
            progress,
          )!;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: currentColor,
              border: Border(
                bottom: BorderSide(
                  color: LandingScreen._cardBorder.withValues(alpha: progress),
                ),
              ),
            ),
            child: child,
          );
        },
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: LandingScreen._forestGreen,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'm',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'serif',
                          height: 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Methus',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: LandingScreen._textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: LandingScreen._textPrimary,
                        side: const BorderSide(color: Color(0xFFD5DDD8)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _goToLogin(context),
                      child: const Text(
                        'Đăng nhập',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 30),
      decoration: BoxDecoration(
        color: _forestGreen,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'GIẢI TÍCH & ĐẠI SỐ',
            style: TextStyle(
              color: Color(0xFFC5E49A),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Ôn đúng chỗ hổng.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 38,
              fontWeight: FontWeight.w800,
              height: 1.12,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: const Text(
              'Luyện thi tập trung, chẩn đoán lỗ hổng và hỏi đáp có kiểm duyệt cho Toán đại cương.',
              style: TextStyle(
                color: Color(0xFFD5E2DC),
                fontSize: 15,
                height: 1.48,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _limeAccent,
                  foregroundColor: _textPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _goToLogin(context),
                child: const Text(
                  'Bắt đầu',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _textPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _openQuickTrial(context),
                child: const Text(
                  'Thi thử',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: const [
            Text(
              'Tính năng chính',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 660;
            final cards = [
              _FeatureCard(
                icon: Icons.lock_outline_rounded,
                title: 'Thi Tập trung',
                subtitle: 'Toàn màn hình & Phát hiện khi thoát ra ngoài',
                footer: Container(),
              ),
              _FeatureCard(
                icon: Icons.bar_chart_rounded,
                title: 'Năng lực lớp',
                subtitle: 'Gợi ý trọng tâm ôn tập',
                footer: Container(),
              ),
              _FeatureCard(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'Hỏi đáp',
                subtitle: 'Gửi câu hỏi chuẩn hóa',
                footer: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAF9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEDF2EE)),
                  ),
                  child: const Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _FlowPill(
                              text: 'SV gửi',
                              bgColor: Colors.white,
                              textColor: _textPrimary,
                              borderColor: _cardBorder,
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 3),
                            child: Icon(
                              Icons.arrow_forward,
                              size: 13,
                              color: _textMuted,
                            ),
                          ),
                          Expanded(
                            child: _FlowPill(
                              text: 'GV duyệt',
                              bgColor: Color(0xFFFEF3C7),
                              textColor: Color(0xFF92400E),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 3),
                            child: Icon(
                              Icons.arrow_forward,
                              size: 13,
                              color: _textMuted,
                            ),
                          ),
                          Expanded(
                            child: _FlowPill(
                              text: 'Lớp xem',
                              bgColor: Color(0xFFDCFCE7),
                              textColor: Color(0xFF166534),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ];

            if (isWide) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 14),
                    Expanded(child: cards[1]),
                    const SizedBox(width: 14),
                    Expanded(child: cards[2]),
                  ],
                ),
              );
            }

            return Column(
              children: [
                cards[0],
                const SizedBox(height: 12),
                cards[1],
                const SizedBox(height: 12),
                cards[2],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildTestimonialsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Đánh giá',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 660;
            const cards = [
              _TestimonialCard(
                quote:
                    '“Thi tập trung giúp mình không mở tab khác khi làm đề Giải tích.”',
                author: 'Minh Anh',
                role: 'SV Kỹ thuật',
              ),
              _TestimonialCard(
                quote:
                    '“Mục Hỏi đáp gọn, chỉ hiện câu đã được giảng viên duyệt nên dễ tra.”',
                author: 'Hoàng Nam',
                role: 'SV Năm 1',
              ),
              _TestimonialCard(
                quote:
                    '“Biểu đồ năng lực lớp giúp cả lớp tập trung ôn đúng phần Khử Gauss.”',
                author: 'Ngọc Hân',
                role: 'SV KHDL',
              ),
            ];

            if (isWide) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 14),
                    Expanded(child: cards[1]),
                    const SizedBox(width: 14),
                    Expanded(child: cards[2]),
                  ],
                ),
              );
            }

            return Column(
              children: [
                cards[0],
                const SizedBox(height: 12),
                cards[1],
                const SizedBox(height: 12),
                cards[2],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.footer,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: LandingScreen._cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6F4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD9E2DC)),
                ),
                child: Icon(icon, color: LandingScreen._forestGreen, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: LandingScreen._textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: LandingScreen._textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          footer,
        ],
      ),
    );
  }
}

class _MiniMasteryBar extends StatelessWidget {
  const _MiniMasteryBar({required this.label, required this.progress});

  final String label;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: LandingScreen._textMuted,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFE5EBE7),
              color: LandingScreen._forestGreen,
            ),
          ),
        ),
      ],
    );
  }
}

class _FlowPill extends StatelessWidget {
  const _FlowPill({
    required this.text,
    required this.bgColor,
    required this.textColor,
    this.borderColor,
  });

  final String text;
  final Color bgColor;
  final Color textColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TestimonialCard extends StatelessWidget {
  const _TestimonialCard({
    required this.quote,
    required this.author,
    required this.role,
  });

  final String quote;
  final String author;
  final String role;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: LandingScreen._cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            quote,
            style: const TextStyle(
              color: LandingScreen._textPrimary,
              fontSize: 13.5,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 14),
          RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 12.5,
                color: LandingScreen._textMuted,
              ),
              children: [
                TextSpan(
                  text: author,
                  style: const TextStyle(
                    color: LandingScreen._textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(text: ' · $role'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickTrialSheet extends StatefulWidget {
  const _QuickTrialSheet();

  @override
  State<_QuickTrialSheet> createState() => _QuickTrialSheetState();
}

class _QuickTrialSheetState extends State<_QuickTrialSheet> {
  int? _selectedOption;
  bool _submitted = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const options = ['0', '1', '3', 'Không tồn tại'];
    const correctIndex = 2;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Thi thử nhanh',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Câu hỏi: Tính giới hạn lim(x→0) sin(3x) / x =',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
          ...List.generate(options.length, (i) {
            final isSelected = _selectedOption == i;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  backgroundColor: _submitted && i == correctIndex
                      ? const Color(0xFFDCFCE7)
                      : isSelected
                      ? theme.colorScheme.primaryContainer
                      : null,
                ),
                onPressed: _submitted
                    ? null
                    : () => setState(() => _selectedOption = i),
                child: Text('${String.fromCharCode(65 + i)}. ${options[i]}'),
              ),
            );
          }),
          if (_submitted) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _selectedOption == correctIndex
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _selectedOption == correctIndex
                    ? 'Chính xác! lim(x→0) sin(3x)/x = 3 · lim(u→0) sin(u)/u = 3.'
                    : 'Chưa đúng. Đáp án đúng là C (3), do sin(3x)/x = 3·sin(3x)/(3x) → 3.',
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (!_submitted)
            FilledButton(
              onPressed: _selectedOption == null
                  ? null
                  : () => setState(() => _submitted = true),
              child: const Text('Kiểm tra đáp án'),
            )
          else
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                unawaited(Navigator.of(context).pushNamed('/dang-nhap'));
              },
              icon: const Icon(Icons.login_rounded),
              label: const Text('Đăng nhập để lưu tiến độ & luyện thêm'),
            ),
        ],
      ),
    );
  }
}
