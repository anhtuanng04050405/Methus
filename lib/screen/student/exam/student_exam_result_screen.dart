import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Trang kết quả & xem lại chi tiết bài làm của Học sinh (hiển thị ngay sau khi nộp bài
/// hoặc khi học sinh nhấn "Xem bài làm" ở danh sách kíp thi).
class StudentExamResultScreen extends StatefulWidget {
  const StudentExamResultScreen({
    super.key,
    required this.assignment,
    required this.examConfig,
    required this.submission,
    this.justSubmitted = false,
    this.autoSubmitted = false,
    this.submitReason,
  });

  final AssignmentModel assignment;
  final AssignmentExamConfig examConfig;
  final SubmissionModel submission;
  final bool justSubmitted;
  final bool autoSubmitted;
  final String? submitReason;

  @override
  State<StudentExamResultScreen> createState() =>
      _StudentExamResultScreenState();
}

class _StudentExamResultScreenState extends State<StudentExamResultScreen> {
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
    final sub = widget.submission;
    final questions = widget.examConfig.questions;
    final quizData = StudentQuizSubmissionData.tryParse(sub.content);
    final eval = quizData?.evaluate(
      questions,
      maxScore: widget.assignment.maxScore,
    );
    final effectiveScore = resolveSubmissionScore(
      sub,
      widget.examConfig,
      maxScore: widget.assignment.maxScore,
    );
    final wasAutoSubmitted =
        widget.autoSubmitted || (quizData?.autoSubmitted ?? false);
    final effectiveReason =
        widget.submitReason ?? quizData?.submitReason;
    final wasLeftScreen =
        effectiveReason == StudentQuizSubmissionData.reasonLeftScreen;

    return Scaffold(
      backgroundColor: MethusSubpageAppBar.bgSurface,
      appBar: MethusSubpageAppBar(
        title: 'Kết quả kíp thi',
        subtitle: widget.assignment.title,
        scrollProgress: _scrollProgress,
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (widget.justSubmitted)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: wasLeftScreen
                      ? const Color(0xFFFEE2E2)
                      : (wasAutoSubmitted
                            ? const Color(0xFFFEF3C7)
                            : const Color(0xFFDCFCE7)),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: wasLeftScreen
                        ? const Color(0xFFFCA5A5)
                        : (wasAutoSubmitted
                              ? const Color(0xFFFCD34D)
                              : const Color(0xFF86EFAC)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      wasLeftScreen
                          ? Icons.warning_amber_rounded
                          : (wasAutoSubmitted
                                ? Icons.timer_off_outlined
                                : Icons.check_circle_outline_rounded),
                      color: wasLeftScreen
                          ? const Color(0xFFB91C1C)
                          : (wasAutoSubmitted
                                ? const Color(0xFFB45309)
                                : const Color(0xFF15803D)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        wasLeftScreen
                            ? 'Phát hiện thoát màn hình làm bài — hệ thống đã tự động nộp bài và chấm điểm.'
                            : (wasAutoSubmitted
                                  ? 'Đã hết thời gian làm bài — hệ thống đã tự động thu bài và chấm điểm.'
                                  : 'Đã nộp bài thành công! Hệ thống đã chấm điểm tự động cho bài làm của bạn.'),
                        style: TextStyle(
                          color: wasLeftScreen
                              ? const Color(0xFF991B1B)
                              : (wasAutoSubmitted
                                    ? const Color(0xFF92400E)
                                    : const Color(0xFF14532D)),
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Thẻ điểm tổng kết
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
                    'Điểm bài thi của bạn',
                    style: TextStyle(
                      color: MethusSubpageAppBar.textMuted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    effectiveScore != null
                        ? '$effectiveScore / ${widget.assignment.maxScore}'
                        : 'Chờ chấm',
                    style: const TextStyle(
                      color: MethusSubpageAppBar.forestGreen,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  if (eval != null && eval.totalQuestions > 0) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        _ResultBadge(
                          icon: Icons.check_circle_rounded,
                          text:
                              'Đúng ${eval.correctCount}/${eval.totalQuestions} câu',
                          bg: const Color(0xFFEDF6ED),
                          fg: const Color(0xFF15803D),
                        ),
                        _ResultBadge(
                          icon: Icons.fact_check_outlined,
                          text:
                              'Đã làm ${eval.answeredCount}/${eval.totalQuestions} câu',
                          bg: const Color(0xFFF3F4F6),
                          fg: MethusSubpageAppBar.textPrimary,
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    'Thời gian nộp: ${formatDateTimeVi(sub.submittedAt)}'
                    '${wasLeftScreen ? ' • Tự nộp do thoát màn hình' : (wasAutoSubmitted ? ' • Tự động thu bài' : '')}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: MethusSubpageAppBar.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                  if (sub.feedback != null &&
                      sub.feedback!.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: MethusSubpageAppBar.cardBorder,
                        ),
                      ),
                      child: Text(
                        'Nhận xét của giảng viên: ${sub.feedback!.trim()}',
                        style: const TextStyle(
                          color: MethusSubpageAppBar.textPrimary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            const Text(
              'Chi tiết bài làm của bạn',
              style: TextStyle(
                color: MethusSubpageAppBar.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),

            if (quizData != null && questions.isNotEmpty)
              for (final q in questions)
                _buildQuestionReviewCard(
                  q,
                  selectedLabel: quizData.selectedFor(q.number),
                )
            else ...[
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
                    if (sub.content != null && sub.content!.trim().isNotEmpty)
                      SelectableText(sub.content!.trim()),
                    if (sub.fileUrl != null &&
                        sub.fileUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SelectableText('Tệp đính kèm: ${sub.fileUrl!.trim()}'),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionReviewCard(ExamQuestion q, {String? selectedLabel}) {
    final picked = selectedLabel?.toUpperCase();
    final right = q.correctLabel?.toUpperCase();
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
                        text: 'Câu ${q.number}. ',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: MethusSubpageAppBar.forestGreen,
                        ),
                      ),
                      TextSpan(
                        text: q.question,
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
          for (final opt in q.options)
            _buildOptionReviewTile(opt, pickedLabel: picked),
        ],
      ),
    );
  }

  Widget _buildOptionReviewTile(ExamOption opt, {String? pickedLabel}) {
    final isPicked = pickedLabel == opt.label.toUpperCase();
    final isRight = opt.isCorrect;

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
              opt.label,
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
              opt.text,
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

class _ResultBadge extends StatelessWidget {
  const _ResultBadge({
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
