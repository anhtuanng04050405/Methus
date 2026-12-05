import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/exam/exam_question_review_card.dart';
import 'package:demo_app/screen/student/exam/interview_review_widgets.dart';
import 'package:demo_app/screen/student/exam/student_interview_review_screen.dart';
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
    final questions = widget.examConfig.resolveQuestionsForSubmission(
      widget.quizData,
    );
    final displayNumberByBankId = <int, int>{
      for (var i = 0; i < questions.length; i++) questions[i].number: i + 1,
    };
    final wrongQuestions = widget.quizData.wrongQuestionsFrom(questions);
    final interviewRecords = widget.quizData.interviewRecords;
    final wrongInterviewRecords = widget.quizData.wrongInterviewRecords;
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
                          wrongQuestions.isEmpty &&
                                  wrongInterviewRecords.isEmpty
                              ? 'Không có câu sai'
                              : 'Tổng ${wrongQuestions.length + wrongInterviewRecords.length} câu sai',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color:
                                wrongQuestions.isEmpty &&
                                    wrongInterviewRecords.isEmpty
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
                      if (questions.isNotEmpty)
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
                      if (wrongInterviewRecords.isNotEmpty)
                        _SummaryBadge(
                          icon: Icons.psychology_alt_outlined,
                          text:
                              'Vấn đáp sai ${wrongInterviewRecords.length}/${interviewRecords.length}',
                          bg: const Color(0xFFFEE2E2),
                          fg: const Color(0xFFB91C1C),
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
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => StudentInterviewReviewScreen(
                              assignment: widget.assignment,
                              submission: widget.submission,
                            ),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: MethusSubpageAppBar.forestGreen,
                        side: const BorderSide(
                          color: MethusSubpageAppBar.cardBorder,
                        ),
                      ),
                      icon: const Icon(Icons.psychology_alt_outlined),
                      label: const Text('Xem lại vấn đáp & Đánh giá AI'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Câu trắc nghiệm sai (${wrongQuestions.length})',
              style: const TextStyle(
                color: MethusSubpageAppBar.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (wrongQuestions.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: MethusSubpageAppBar.cardBorder),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      size: 28,
                      color: Color(0xFF16A34A),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tuyệt vời! Bạn không làm sai câu trắc nghiệm nào trong bài này.',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: MethusSubpageAppBar.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final q in wrongQuestions)
                ExamQuestionReviewCard(
                  question: q,
                  displayNumber: displayNumberByBankId[q.number] ?? q.number,
                  selectedLabel: widget.quizData.selectedFor(q.number),
                  trueFalseSelections: widget.quizData.trueFalseFor(q.number),
                ),
            const SizedBox(height: 18),
            Text(
              'Câu vấn đáp sai (${wrongInterviewRecords.length})',
              style: const TextStyle(
                color: MethusSubpageAppBar.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (interviewRecords.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: MethusSubpageAppBar.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.psychology_alt_outlined,
                          color: MethusSubpageAppBar.forestGreen,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Câu vấn đáp sai với AI',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: MethusSubpageAppBar.textPrimary,
                            ),
                          ),
                        ),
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
                    const SizedBox(height: 8),
                    const Text(
                      'Đang phát triển — Các câu vấn đáp làm sai sẽ hiển thị tại đây khi hệ thống vấn đáp AI được tích hợp.',
                      style: TextStyle(
                        color: MethusSubpageAppBar.textMuted,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              )
            else if (wrongInterviewRecords.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: MethusSubpageAppBar.cardBorder),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      size: 28,
                      color: Color(0xFF16A34A),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Bạn không làm sai câu vấn đáp nào trong bài này.',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: MethusSubpageAppBar.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final record in wrongInterviewRecords)
                InterviewQuestionReviewCard(record: record),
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
