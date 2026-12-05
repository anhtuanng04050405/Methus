import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/exam/exam_question_review_card.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình chi tiết các câu làm sai của Học sinh trong một bài tập / kíp thi.
class StudentAssignmentWrongQuestionsScreen extends StatefulWidget {
  const StudentAssignmentWrongQuestionsScreen({
    super.key,
    required this.classModel,
    required this.assignment,
    required this.examConfig,
    required this.submission,
    required this.quizData,
  });

  final ClassModel classModel;
  final AssignmentModel assignment;
  final AssignmentExamConfig examConfig;
  final SubmissionModel submission;
  final StudentQuizSubmissionData quizData;

  @override
  State<StudentAssignmentWrongQuestionsScreen> createState() =>
      _StudentAssignmentWrongQuestionsScreenState();
}

class _StudentAssignmentWrongQuestionsScreenState
    extends State<StudentAssignmentWrongQuestionsScreen> {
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
    final questions = widget.examConfig.questions;
    final wrongQuestions = widget.quizData.wrongQuestionsFrom(questions);
    final eval = widget.quizData.evaluate(
      questions,
      maxScore: widget.assignment.maxScore,
    );
    final effectiveScore = resolveSubmissionScore(
      widget.submission,
      widget.examConfig,
      maxScore: widget.assignment.maxScore,
    );

    final unansweredCount = wrongQuestions.where((q) {
      final picked = widget.quizData.selectedFor(q.number)?.trim();
      return picked == null || picked.isEmpty;
    }).length;
    final pickedWrongCount = wrongQuestions.length - unansweredCount;

    final courseName = widget.classModel.course?.name.trim() ?? '';
    final classLabel = courseName.isNotEmpty
        ? '$courseName • ${widget.classModel.name}'
        : widget.classModel.name;

    return Scaffold(
      backgroundColor: MethusSubpageAppBar.bgSurface,
      appBar: MethusSubpageAppBar(
        title: widget.assignment.title,
        subtitle: '$classLabel • Câu sai',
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
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          wrongQuestions.isEmpty
                              ? 'Không có câu sai'
                              : 'Tổng ${wrongQuestions.length}/${questions.length} câu sai',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: wrongQuestions.isEmpty
                                ? const Color(0xFF15803D)
                                : const Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                      if (effectiveScore != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDF6ED),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Điểm: $effectiveScore/${widget.assignment.maxScore}',
                            style: const TextStyle(
                              color: MethusSubpageAppBar.forestGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _SummaryBadge(
                        icon: Icons.check_circle_outline_rounded,
                        text: 'Đúng ${eval.correctCount}/${questions.length}',
                        bg: const Color(0xFFEDF6ED),
                        fg: const Color(0xFF15803D),
                      ),
                      if (pickedWrongCount > 0)
                        _SummaryBadge(
                          icon: Icons.cancel_outlined,
                          text: 'Chọn sai $pickedWrongCount',
                          bg: const Color(0xFFFEE2E2),
                          fg: const Color(0xFFB91C1C),
                        ),
                      if (unansweredCount > 0)
                        _SummaryBadge(
                          icon: Icons.help_outline_rounded,
                          text: 'Chưa chọn $unansweredCount',
                          bg: const Color(0xFFF3F4F6),
                          fg: MethusSubpageAppBar.textMuted,
                        ),
                    ],
                  ),
                  if (widget.submission.submittedAt != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Nộp lúc: ${formatDateTimeVi(widget.submission.submittedAt)}',
                      style: const TextStyle(
                        color: MethusSubpageAppBar.textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (wrongQuestions.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: MethusSubpageAppBar.cardBorder),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      size: 44,
                      color: Color(0xFF16A34A),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Tuyệt vời! Bạn không làm sai câu nào trong bài này.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: MethusSubpageAppBar.textPrimary,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Text(
                'Các câu cần ôn lại (${wrongQuestions.length})',
                style: const TextStyle(
                  color: MethusSubpageAppBar.textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              for (final q in wrongQuestions)
                ExamQuestionReviewCard(
                  question: q,
                  selectedLabel: widget.quizData.selectedFor(q.number),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryBadge extends StatelessWidget {
  const _SummaryBadge({
    required this.icon,
    required this.text,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: fg,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
