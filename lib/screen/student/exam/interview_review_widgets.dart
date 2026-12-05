import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:flutter/material.dart';

/// Thẻ hiển thị "Đánh giá của AI" (hiển thị trạng thái "Đang phát triển" khi chưa có dữ liệu AI).
class AiEvaluationCard extends StatelessWidget {
  const AiEvaluationCard({
    super.key,
    this.aiSummary,
    this.description =
        'Tính năng phân tích và nhận xét chi tiết bằng AI đang được phát triển.',
  });

  final String? aiSummary;
  final String description;

  @override
  Widget build(BuildContext context) {
    final hasSummary = aiSummary != null && aiSummary!.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MethusSubpageAppBar.cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_outlined,
                color: MethusSubpageAppBar.forestGreen,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Đánh giá của AI',
                  style: TextStyle(
                    color: MethusSubpageAppBar.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!hasSummary)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFFCD34D)),
                  ),
                  child: const Text(
                    'Đang phát triển',
                    style: TextStyle(
                      color: Color(0xFFB45309),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            hasSummary ? aiSummary!.trim() : description,
            style: TextStyle(
              color: hasSummary
                  ? MethusSubpageAppBar.textPrimary
                  : MethusSubpageAppBar.textMuted,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ hiển thị một câu hỏi vấn đáp cùng câu trả lời của học sinh và nhận xét.
class InterviewQuestionReviewCard extends StatelessWidget {
  const InterviewQuestionReviewCard({super.key, required this.record});

  final InterviewQuestionRecord record;

  @override
  Widget build(BuildContext context) {
    final isCorrect = record.isCorrect;
    final badgeBg = isCorrect == null
        ? const Color(0xFFF3F4F6)
        : (isCorrect ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2));
    final badgeFg = isCorrect == null
        ? MethusSubpageAppBar.textMuted
        : (isCorrect ? const Color(0xFF15803D) : const Color(0xFFB91C1C));
    final badgeLabel = isCorrect == null
        ? 'Đã ghi nhận'
        : (isCorrect ? 'Đúng' : 'Sai');

    final hasStudentAnswer =
        record.studentAnswer != null &&
        record.studentAnswer!.trim().isNotEmpty;
    final hasExpectedAnswer =
        record.expectedAnswer != null &&
        record.expectedAnswer!.trim().isNotEmpty;
    final hasFeedback =
        record.aiFeedback != null && record.aiFeedback!.trim().isNotEmpty;
    final hasLecturerFeedback =
        record.lecturerFeedback != null &&
        record.lecturerFeedback!.trim().isNotEmpty;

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
                        text: 'Câu vấn đáp ${record.number}. ',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: MethusSubpageAppBar.forestGreen,
                        ),
                      ),
                      TextSpan(
                        text: record.question,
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
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isCorrect == false
                  ? const Color(0xFFFEF2F2)
                  : const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isCorrect == false
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFFE5E7EB),
              ),
            ),
            child: Text(
              'Câu trả lời của bạn: ${hasStudentAnswer ? record.studentAnswer!.trim() : 'Chưa có câu trả lời'}',
              style: TextStyle(
                fontSize: 13,
                color: isCorrect == false
                    ? const Color(0xFF991B1B)
                    : MethusSubpageAppBar.textPrimary,
              ),
            ),
          ),
          if (hasExpectedAnswer) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEDF6ED),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Text(
                'Đáp án / Gợi ý chuẩn: ${record.expectedAnswer!.trim()}',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF14532D),
                ),
              ),
            ),
          ],
          if (hasFeedback) ...[
            const SizedBox(height: 8),
            Text(
              'Nhận xét AI: ${record.aiFeedback!.trim()}',
              style: const TextStyle(
                fontSize: 12.5,
                color: MethusSubpageAppBar.textMuted,
                height: 1.4,
              ),
            ),
          ],
          if (hasLecturerFeedback) ...[
            const SizedBox(height: 8),
            Text(
              'Nhận xét Giảng viên: ${record.lecturerFeedback!.trim()}',
              style: const TextStyle(
                fontSize: 12.5,
                color: MethusSubpageAppBar.forestGreen,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
