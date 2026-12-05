import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/exam/interview_review_widgets.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:flutter/material.dart';

/// Màn hình xem lại phần vấn đáp AI và đánh giá của AI cho một bài thi đã hoàn thành.
class StudentInterviewReviewScreen extends StatefulWidget {
  const StudentInterviewReviewScreen({
    super.key,
    required this.assignment,
    required this.submission,
  });

  final AssignmentModel assignment;
  final SubmissionModel submission;

  @override
  State<StudentInterviewReviewScreen> createState() =>
      _StudentInterviewReviewScreenState();
}

class _StudentInterviewReviewScreenState
    extends State<StudentInterviewReviewScreen> {
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);

  @override
  void dispose() {
    _scrollProgress.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final progress = (notification.metrics.pixels / 80).clamp(0.0, 1.0);
    if ((progress - _scrollProgress.value).abs() > 0.01) {
      _scrollProgress.value = progress;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final quizData = StudentQuizSubmissionData.resolveFromSubmission(
      widget.submission,
    );
    final interviewScore = quizData?.interviewScore;
    final interviewRecords =
        quizData?.interviewRecords ?? const <InterviewQuestionRecord>[];
    final wrongCount = quizData?.wrongInterviewRecords.length ?? 0;

    return Scaffold(
      backgroundColor: MethusSubpageAppBar.bgSurface,
      appBar: MethusSubpageAppBar(
        title: 'Xem lại vấn đáp',
        subtitle: widget.assignment.title,
        scrollProgress: _scrollProgress,
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: MethusSubpageAppBar.cardBorder),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text(
                    'Điểm vấn đáp của bạn',
                    style: TextStyle(
                      color: MethusSubpageAppBar.textMuted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    interviewScore != null
                        ? '$interviewScore / ${widget.assignment.maxScore}'
                        : 'Chờ AI chấm',
                    style: const TextStyle(
                      color: MethusSubpageAppBar.forestGreen,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDF6ED),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 15,
                              color: Color(0xFF15803D),
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Đã hoàn thành vấn đáp',
                              style: TextStyle(
                                color: Color(0xFF15803D),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (interviewRecords.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: wrongCount > 0
                                ? const Color(0xFFFEE2E2)
                                : const Color(0xFFEDF6ED),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            wrongCount > 0
                                ? 'Sai $wrongCount/${interviewRecords.length} câu vấn đáp'
                                : 'Đúng ${interviewRecords.length}/${interviewRecords.length} câu vấn đáp',
                            style: TextStyle(
                              color: wrongCount > 0
                                  ? const Color(0xFFB91C1C)
                                  : const Color(0xFF15803D),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AiEvaluationCard(
              aiSummary: quizData?.interviewAiSummary,
              description:
                  'Đang phát triển — Đánh giá tổng quan của AI về phần vấn đáp sẽ hiển thị tại đây sau khi kỹ sư AI tích hợp.',
            ),
            const SizedBox(height: 18),
            const Text(
              'Chi tiết câu hỏi vấn đáp',
              style: TextStyle(
                color: MethusSubpageAppBar.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (interviewRecords.isEmpty)
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: MethusSubpageAppBar.cardBorder),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(
                      Icons.psychology_alt_outlined,
                      size: 40,
                      color: MethusSubpageAppBar.forestGreen,
                    ),
                    const SizedBox(height: 10),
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
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Lịch sử các câu hỏi và câu trả lời vấn đáp với AI đang được phát triển.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: MethusSubpageAppBar.textMuted,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final record in interviewRecords)
                InterviewQuestionReviewCard(record: record),
          ],
        ),
      ),
    );
  }
}
