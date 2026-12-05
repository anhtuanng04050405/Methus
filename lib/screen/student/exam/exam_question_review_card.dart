import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:flutter/material.dart';

/// Thẻ hiển thị một câu hỏi trắc nghiệm cùng đáp án học sinh đã chọn và đáp án đúng.
class ExamQuestionReviewCard extends StatelessWidget {
  const ExamQuestionReviewCard({
    super.key,
    required this.question,
    this.selectedLabel,
  });

  final ExamQuestion question;
  final String? selectedLabel;

  @override
  Widget build(BuildContext context) {
    final trimmedPicked = selectedLabel?.trim().toUpperCase();
    final picked = (trimmedPicked == null || trimmedPicked.isEmpty)
        ? null
        : trimmedPicked;
    final right = question.correctLabel?.trim().toUpperCase();
    final isCorrect = picked != null && right != null && picked == right;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MethusSubpageAppBar.cardBorder),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Câu ${question.number}. ',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: MethusSubpageAppBar.forestGreen,
                        ),
                      ),
                      TextSpan(
                        text: question.question,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: MethusSubpageAppBar.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 14.5, height: 1.35),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: picked == null
                      ? const Color(0xFFF3F4F6)
                      : isCorrect
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  picked == null
                      ? 'Chưa chọn'
                      : (isCorrect ? 'Đúng' : 'Sai'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: picked == null
                        ? MethusSubpageAppBar.textMuted
                        : isCorrect
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB91C1C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final opt in question.options)
            _OptionReviewTile(option: opt, pickedLabel: picked),
        ],
      ),
    );
  }
}

class _OptionReviewTile extends StatelessWidget {
  const _OptionReviewTile({required this.option, this.pickedLabel});

  final ExamOption option;
  final String? pickedLabel;

  @override
  Widget build(BuildContext context) {
    final isPicked = pickedLabel == option.label.trim().toUpperCase();
    final isRight = option.isCorrect;

    Color bg = const Color(0xFFF9FAFB);
    Color border = const Color(0xFFE5E7EB);
    if (isRight) {
      bg = const Color(0xFFEDF6ED);
      border = const Color(0xFF86EFAC);
    } else if (isPicked && !isRight) {
      bg = const Color(0xFFFEF2F2);
      border = const Color(0xFFFCA5A5);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isRight
                  ? const Color(0xFF16A34A)
                  : (isPicked ? const Color(0xFFDC2626) : Colors.white),
              border: Border.all(
                color: isRight
                    ? const Color(0xFF16A34A)
                    : (isPicked
                          ? const Color(0xFFDC2626)
                          : MethusSubpageAppBar.cardBorder),
              ),
            ),
            child: Text(
              option.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: (isRight || isPicked)
                    ? Colors.white
                    : MethusSubpageAppBar.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              option.text,
              style: TextStyle(
                color: MethusSubpageAppBar.textPrimary,
                fontSize: 13.5,
                fontWeight: (isRight || isPicked)
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            ),
          ),
          if (isPicked)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(
                'Bạn chọn',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isRight
                      ? const Color(0xFF15803D)
                      : const Color(0xFFB91C1C),
                ),
              ),
            ),
          if (isRight && !isPicked)
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Text(
                'Đáp án đúng',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF15803D),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
