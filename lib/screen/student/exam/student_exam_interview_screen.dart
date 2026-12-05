import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/interview_answers_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình Vấn đáp AI sau khi học sinh nộp bài trắc nghiệm.
///
/// Cho phép học sinh ghi/lưu câu trả lời vấn đáp vào bảng `interview_answers` và `submissions`,
/// sau đó nhấn **Hoàn thành** để đánh dấu đã xong vấn đáp và thoát ra.
class StudentExamInterviewScreen extends StatefulWidget {
  const StudentExamInterviewScreen({
    super.key,
    required this.assignment,
    required this.submission,
    this.submissionsService,
    this.interviewAnswersService,
    this.justSubmitted = false,
    this.autoSubmitted = false,
    this.submitReason,
    this.onCompleted,
  });

  final AssignmentModel assignment;
  final SubmissionModel submission;
  final SubmissionsService? submissionsService;
  final InterviewAnswersService? interviewAnswersService;
  final bool justSubmitted;
  final bool autoSubmitted;
  final String? submitReason;
  final VoidCallback? onCompleted;

  @override
  State<StudentExamInterviewScreen> createState() =>
      _StudentExamInterviewScreenState();
}

class _StudentExamInterviewScreenState
    extends State<StudentExamInterviewScreen> {
  late final SubmissionsService _submissionsService;
  late final InterviewAnswersService _interviewAnswersService;
  late final TextEditingController _interviewAnswerCtrl;
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);
  bool _isSaving = false;
  bool _hasCompleted = false;

  @override
  void initState() {
    super.initState();
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    _interviewAnswersService =
        widget.interviewAnswersService ?? InterviewAnswersService();
    final parsed = StudentQuizSubmissionData.resolveFromSubmission(
      widget.submission,
    );
    final initialAnswer = parsed?.interviewRecords.isNotEmpty == true
        ? (parsed!.interviewRecords.first.studentAnswer ?? '')
        : '';
    _interviewAnswerCtrl = TextEditingController(text: initialAnswer);
  }

  @override
  void dispose() {
    _interviewAnswerCtrl.dispose();
    _scrollProgress.dispose();
    super.dispose();
  }

  Future<void> _completeInterviewAndExit() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final now = DateTime.now();
      final parsed =
          StudentQuizSubmissionData.resolveFromSubmission(widget.submission) ??
          const StudentQuizSubmissionData(answers: {});
      final answerText = _interviewAnswerCtrl.text.trim();
      var nextRecords = parsed.interviewRecords;
      if (answerText.isNotEmpty) {
        final record = InterviewQuestionRecord(
          submissionId: widget.submission.id,
          number: 1,
          question: 'Giải thích & bảo vệ bài làm: ${widget.assignment.title}',
          studentAnswer: answerText,
        );
        if (nextRecords.isEmpty) {
          nextRecords = [record];
        } else {
          nextRecords = [
            nextRecords.first.copyWith(studentAnswer: answerText),
            ...nextRecords.skip(1),
          ];
        }
        await _interviewAnswersService.upsertAnswers(
          submissionId: widget.submission.id,
          records: nextRecords,
        );
      }
      final updatedData = parsed.copyWith(
        interviewCompleted: true,
        interviewCompletedAt: now,
        interviewRecords: nextRecords,
      );
      await _submissionsService.update(
        widget.submission.id,
        content: updatedData.encodeContent(),
        interviewCompleted: true,
        interviewCompletedAt: now,
      );
      if (!mounted) return;
      _hasCompleted = true;
      widget.onCompleted?.call();
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showErrorMessageSnackBar(context, 'Không thể hoàn thành vấn đáp: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final quizData = StudentQuizSubmissionData.resolveFromSubmission(
      widget.submission,
    );
    final effectiveReason = widget.submitReason ?? quizData?.submitReason;
    final wasLeftScreen =
        effectiveReason == StudentQuizSubmissionData.reasonLeftScreen;
    final wasAutoSubmitted =
        widget.autoSubmitted || (quizData?.autoSubmitted ?? false);

    return PopScope(
      canPop: _hasCompleted,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          showErrorMessageSnackBar(
            context,
            'Bạn bắt buộc phải hoàn thành phần vấn đáp trước khi thoát.',
          );
        }
      },
      child: Scaffold(
        backgroundColor: MethusSubpageAppBar.bgSurface,
        appBar: MethusSubpageAppBar(
          title: 'Vấn đáp AI',
          subtitle: widget.assignment.title,
          scrollProgress: _scrollProgress,
          showBackButton: false,
        ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.justSubmitted) ...[
                    Container(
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
                                  ? 'Phát hiện thoát màn hình làm bài — hệ thống đã tự động nộp bài. Vui lòng hoàn thành phần vấn đáp để xem điểm.'
                                  : (wasAutoSubmitted
                                        ? 'Đã hết thời gian làm bài — hệ thống đã tự động thu bài. Vui lòng hoàn thành phần vấn đáp để xem điểm.'
                                        : 'Đã nộp bài trắc nghiệm thành công! Vui lòng hoàn thành phần vấn đáp để xem điểm bài làm.'),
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
                    const SizedBox(height: 16),
                  ],
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: MethusSubpageAppBar.cardBorder),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDF6ED),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.psychology_alt_outlined,
                            size: 34,
                            color: MethusSubpageAppBar.forestGreen,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Vấn đáp AI kiểm tra hiểu bài',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: MethusSubpageAppBar.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Khu vực vấn đáp thông minh bằng AI dành cho kỹ sư AI tích hợp.\n'
                          'Bạn có thể ghi nhanh phần giải thích bên dưới (nếu muốn) rồi nhấn "Hoàn thành" để lưu bài làm vấn đáp và mở khoá điểm.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: MethusSubpageAppBar.textMuted,
                            fontSize: 13.5,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          key: const ValueKey('interviewAnswerField'),
                          controller: _interviewAnswerCtrl,
                          maxLines: 3,
                          decoration: InputDecoration(
                            labelText:
                                'Phần trả lời / giải thích vấn đáp (tuỳ chọn)',
                            hintText:
                                'Nhập lập luận hoặc giải thích cách làm bài của bạn để giảng viên xem lại...',
                            alignLabelWithHint: true,
                            filled: true,
                            fillColor: const Color(0xFFF9FAFB),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: MethusSubpageAppBar.cardBorder,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: MethusSubpageAppBar.cardBorder,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            key: const ValueKey('completeInterviewButton'),
                            onPressed: _isSaving
                                ? null
                                : _completeInterviewAndExit,
                            style: FilledButton.styleFrom(
                              backgroundColor: MethusSubpageAppBar.forestGreen,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.check_circle_outline),
                            label: const Text(
                              'Hoàn thành',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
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
}
