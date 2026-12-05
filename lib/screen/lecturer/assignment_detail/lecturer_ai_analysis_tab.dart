import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:flutter/material.dart';

/// Tab "Phân tích AI" trên màn hình chi tiết bài tập của Giảng viên.
/// Hiện để trạng thái "Đang phát triển" để kỹ sư AI tích hợp sau.
class LecturerAiAnalysisTab extends StatelessWidget {
  const LecturerAiAnalysisTab({
    super.key,
    required this.assignment,
    required this.examConfig,
    required this.submissions,
  });

  final AssignmentModel assignment;
  final AssignmentExamConfig examConfig;
  final List<SubmissionModel> submissions;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: MethusSubpageAppBar.cardBorder),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDF6ED),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.auto_awesome_outlined,
                      color: MethusSubpageAppBar.forestGreen,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Phân tích bài làm của học sinh bằng AI',
                          style: TextStyle(
                            color: MethusSubpageAppBar.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 6),
                        _DevelopingBadge(),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Đang phát triển — Tính năng phân tích chi tiết bài làm của học sinh, thống kê lỗi sai phổ biến và đánh giá mức độ hiểu bài bằng AI sẽ sớm được cập nhật tại đây.',
                style: TextStyle(
                  color: MethusSubpageAppBar.textMuted,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: MethusSubpageAppBar.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bài tập: ${assignment.title}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: MethusSubpageAppBar.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Dữ liệu hiện có: ${submissions.length} bài nộp • ${examConfig.questions.length} câu hỏi',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: MethusSubpageAppBar.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DevelopingBadge extends StatelessWidget {
  const _DevelopingBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
    );
  }
}
