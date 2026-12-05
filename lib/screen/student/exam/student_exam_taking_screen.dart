import 'dart:async';

import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/exam/student_exam_interview_screen.dart';
import 'package:demo_app/screen/student/exam/student_exam_result_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:demo_app/widgets/latex_text.dart';
import 'package:flutter/material.dart';

/// Trang làm bài thi trắc nghiệm toàn màn hình của Học sinh:
/// - Chỉ cho phép làm 1 lần trong thời gian mở kíp thi.
/// - Đếm ngược theo thời gian giảng viên giao (hoặc mốc đóng kíp thi nếu sớm hơn).
/// - Tự động thu bài ngay khi hết giờ hoặc khi học sinh bấm "Nộp bài".
/// - Sau khi nộp tự động chấm điểm và chuyển sang [StudentExamResultScreen].
class StudentExamTakingScreen extends StatefulWidget {
  const StudentExamTakingScreen({
    super.key,
    required this.assignment,
    required this.examConfig,
    required this.studentProfile,
    this.submissionsService,
    this.overrideDurationForTest,
    this.onInterviewCompleted,
  });

  final AssignmentModel assignment;
  final AssignmentExamConfig examConfig;
  final UserProfile studentProfile;
  final SubmissionsService? submissionsService;

  /// Tuỳ chọn chỉ dùng cho kiểm thử tự động để mô phỏng hết giờ nhanh.
  final Duration? overrideDurationForTest;
  final VoidCallback? onInterviewCompleted;

  @override
  State<StudentExamTakingScreen> createState() =>
      _StudentExamTakingScreenState();
}

class _StudentExamTakingScreenState extends State<StudentExamTakingScreen>
    with WidgetsBindingObserver {
  late final SubmissionsService _submissionsService;
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);
  final Map<String, String> _answers = {};
  final Map<String, Map<String, bool>> _trueFalseAnswers = {};

  late final DateTime _startedAt;
  late final DateTime _deadline;
  late final List<ExamQuestion> _examQuestions;
  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  bool _isSubmitting = false;
  bool _hasSubmitted = false;
  bool _isConfirmDialogOpen = false;
  bool _isBackWarningDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    _examQuestions = widget.examConfig.generateAttemptQuestions();
    _startedAt = DateTime.now();
    _deadline = widget.overrideDurationForTest != null
        ? _startedAt.add(widget.overrideDurationForTest!)
        : widget.examConfig.computeDeadlineFrom(_startedAt);
    _remainingSeconds = _deadline
        .difference(DateTime.now())
        .inSeconds
        .clamp(0, 86400);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_verifyEligibilityAndStartTimer());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _scrollProgress.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isSubmitting || _hasSubmitted) return;
    // Phát hiện học sinh ẩn app, chuyển ứng dụng khác, tắt màn hình hoặc chuyển tab trình duyệt.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _triggerLeftScreenAutoSubmit();
    }
  }

  void _triggerLeftScreenAutoSubmit() {
    if (_isSubmitting || _hasSubmitted) return;
    if ((_isConfirmDialogOpen || _isBackWarningDialogOpen) &&
        mounted &&
        Navigator.of(context).canPop()) {
      Navigator.of(context).pop(false);
    }
    unawaited(
      _submitExam(
        autoSubmitted: true,
        submitReason: StudentQuizSubmissionData.reasonLeftScreen,
      ),
    );
  }

  Future<void> _verifyEligibilityAndStartTimer() async {
    final now = DateTime.now();
    if (widget.overrideDurationForTest == null &&
        !widget.examConfig.isExamOpenAt(now)) {
      if (!mounted) return;
      showErrorMessageSnackBar(
        context,
        'Kíp thi hiện không trong thời gian mở. Không thể làm bài.',
      );
      Navigator.of(context).pop();
      return;
    }

    // Kiểm tra học sinh đã nộp bài từ trước chưa (đảm bảo chỉ được làm 1 lần).
    try {
      final existing = await _submissionsService.getByAssignmentAndStudent(
        assignmentId: widget.assignment.id,
        studentId: widget.studentProfile.id,
      );
      if (!mounted) return;
      if (existing != null) {
        _hasSubmitted = true;
        final existingQuiz = StudentQuizSubmissionData.resolveFromSubmission(
          existing,
        );
        final isInterviewDone = existingQuiz?.interviewCompleted == true;
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => isInterviewDone
                ? StudentExamResultScreen(
                    assignment: widget.assignment,
                    examConfig: widget.examConfig,
                    submission: existing,
                  )
                : StudentExamInterviewScreen(
                    assignment: widget.assignment,
                    submission: existing,
                    submissionsService: _submissionsService,
                  ),
          ),
        );
        return;
      }
    } catch (_) {}

    if (!mounted) return;
    if (_remainingSeconds <= 0) {
      unawaited(_submitExam(autoSubmitted: true));
      return;
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _hasSubmitted) {
        timer.cancel();
        return;
      }
      final byWallClock = _deadline.difference(DateTime.now()).inSeconds;
      final ticked = _remainingSeconds - 1;
      final left = byWallClock < ticked ? byWallClock : ticked;
      if (left <= 0) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        if (_isConfirmDialogOpen && Navigator.of(context).canPop()) {
          Navigator.of(context).pop(false);
        }
        unawaited(_submitExam(autoSubmitted: true));
      } else {
        setState(() => _remainingSeconds = left);
      }
    });
  }

  String _formatCountdown(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  int get _answeredQuestionCount {
    var count = 0;
    for (final q in _examQuestions) {
      if (q.isTrueFalse) {
        final tf = _trueFalseAnswers['${q.number}'];
        if (tf != null && tf.isNotEmpty) count++;
      } else {
        final picked = _answers['${q.number}'];
        if (picked != null && picked.isNotEmpty) count++;
      }
    }
    return count;
  }

  Future<void> _confirmAndSubmit() async {
    if (_isSubmitting || _hasSubmitted) return;
    final total = _examQuestions.length;
    final answered = _answeredQuestionCount;
    final unanswered = total - answered;

    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận nộp bài'),
        content: Text(
          unanswered > 0
              ? 'Bạn đã chọn $answered/$total câu (còn $unanswered câu chưa chọn).\n'
                    'Lưu ý: Mỗi học sinh chỉ được làm 1 lần duy nhất. Bạn có chắc chắn muốn nộp bài?'
              : 'Bạn đã hoàn thành $answered/$total câu.\n'
                    'Lưu ý: Mỗi học sinh chỉ được làm 1 lần duy nhất. Xác nhận nộp bài ngay?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Làm tiếp'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: MethusSubpageAppBar.forestGreen,
            ),
            child: const Text('Nộp bài'),
          ),
        ],
      ),
    );
    _isConfirmDialogOpen = false;

    if (confirmed == true && mounted) {
      await _submitExam(
        autoSubmitted: false,
        submitReason: StudentQuizSubmissionData.reasonManual,
      );
    }
  }

  Future<void> _submitExam({
    required bool autoSubmitted,
    String? submitReason,
  }) async {
    if (_isSubmitting || _hasSubmitted) return;
    _countdownTimer?.cancel();
    setState(() => _isSubmitting = true);

    final effectiveReason =
        submitReason ??
        (autoSubmitted
            ? StudentQuizSubmissionData.reasonTimeout
            : StudentQuizSubmissionData.reasonManual);
    final questions = _examQuestions;
    final selectedNumbers = questions.map((q) => q.number).toList();
    final now = DateTime.now();
    final tfCopy = {
      for (final entry in _trueFalseAnswers.entries)
        entry.key: Map<String, bool>.from(entry.value),
    };
    final draft = StudentQuizSubmissionData(
      answers: _answers,
      trueFalseAnswers: tfCopy,
      selectedQuestionNumbers: selectedNumbers,
    );
    final eval = draft.evaluate(questions, maxScore: widget.assignment.maxScore);
    final finalData = StudentQuizSubmissionData(
      answers: Map<String, String>.from(_answers),
      trueFalseAnswers: tfCopy,
      selectedQuestionNumbers: selectedNumbers,
      autoSubmitted: autoSubmitted,
      submitReason: effectiveReason,
      startedAt: _startedAt,
      submittedAt: now,
      autoScore: eval.autoScore,
    );

    try {
      SubmissionModel saved;
      try {
        saved = await _submissionsService.create(
          assignmentId: widget.assignment.id,
          studentId: widget.studentProfile.id,
          content: finalData.encodeContent(),
          quizAnswers: {
            'answers': finalData.answers,
            if (tfCopy.isNotEmpty) 'trueFalseAnswers': tfCopy,
            if (selectedNumbers.isNotEmpty) 'questionNumbers': selectedNumbers,
          },
          autoScore: eval.autoScore,
          submitReason: effectiveReason,
        );
      } catch (_) {
        // Nếu đã tồn tại bản ghi (ràng buộc uq_assignment_student), lấy lại bài đã nộp.
        final existing = await _submissionsService.getByAssignmentAndStudent(
          assignmentId: widget.assignment.id,
          studentId: widget.studentProfile.id,
        );
        if (existing == null) rethrow;
        saved = existing;
      }

      if (!mounted) return;
      _hasSubmitted = true;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => StudentExamInterviewScreen(
            assignment: widget.assignment,
            submission: saved,
            submissionsService: _submissionsService,
            justSubmitted: true,
            autoSubmitted: autoSubmitted,
            submitReason: effectiveReason,
            onCompleted: widget.onInterviewCompleted,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      showErrorMessageSnackBar(context, 'Không thể nộp bài: $error');
    }
  }

  void _handleBackAttempt() {
    if (_isSubmitting || _hasSubmitted || _isBackWarningDialogOpen || !mounted) {
      return;
    }
    _isBackWarningDialogOpen = true;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFB45309),
            size: 32,
          ),
          title: const Text(
            'Cảnh báo rời khỏi bài thi',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          content: const Text(
            'Bạn không được phép quay lại trang trước trong khi đang làm bài thi.\n'
            'Vui lòng tiếp tục làm bài hoặc nhấn "Nộp bài" khi đã hoàn thành.',
            style: TextStyle(height: 1.45),
          ),
          actions: [
            FilledButton(
              key: const ValueKey('dismissBackWarningButton'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: MethusSubpageAppBar.forestGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text('Tiếp tục làm bài'),
            ),
          ],
        ),
      ).whenComplete(() {
        _isBackWarningDialogOpen = false;
      }),
    );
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
    final questions = _examQuestions;
    final isUrgent = _remainingSeconds <= 60;

    return PopScope(
      canPop: _hasSubmitted,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackAttempt();
        }
      },
      child: Scaffold(
        backgroundColor: MethusSubpageAppBar.bgSurface,
        appBar: MethusSubpageAppBar(
          title: widget.assignment.title,
          scrollProgress: _scrollProgress,
          showBackButton: false,
          trailingWidget: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isUrgent
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFEDF6ED),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isUrgent
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFFB7D8BA),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 16,
                      color: isUrgent
                          ? const Color(0xFFB91C1C)
                          : MethusSubpageAppBar.forestGreen,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _formatCountdown(_remainingSeconds),
                      key: const ValueKey('examCountdownText'),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: isUrgent
                            ? const Color(0xFFB91C1C)
                            : MethusSubpageAppBar.forestGreen,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('submitExamButton'),
                onPressed: _isSubmitting ? null : _confirmAndSubmit,
                style: FilledButton.styleFrom(
                  backgroundColor: MethusSubpageAppBar.forestGreen,
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Nộp bài'),
              ),
            ],
          ),
        ),
        body: NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: MethusSubpageAppBar.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.assignment.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: MethusSubpageAppBar.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Đã trả lời $_answeredQuestionCount/${questions.length} câu • '
                      'Điểm tối đa: ${widget.assignment.maxScore}',
                      style: const TextStyle(
                        color: MethusSubpageAppBar.textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < questions.length; i++)
                _buildQuestionCard(questions[i], i + 1),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: _isSubmitting ? null : _confirmAndSubmit,
                  style: FilledButton.styleFrom(
                    backgroundColor: MethusSubpageAppBar.forestGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text(
                    'Nộp bài thi',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuestionCard(ExamQuestion q, int displayNumber) {
    final picked = _answers['${q.number}'];
    final tfMap = _trueFalseAnswers['${q.number}'] ?? const <String, bool>{};

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MethusSubpageAppBar.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LatexText(
                  q.question,
                  prefixSpan: TextSpan(
                    text: 'Câu $displayNumber. ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: MethusSubpageAppBar.forestGreen,
                    ),
                  ),
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                    color: MethusSubpageAppBar.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (q.isTrueFalse)
            for (final opt in q.options)
              _buildTrueFalseOptionRow(q.number, opt, tfMap[opt.label.toUpperCase()])
          else
            for (final opt in q.options)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _isSubmitting
                      ? null
                      : () {
                          setState(() {
                            _answers['${q.number}'] = opt.label;
                          });
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: picked == opt.label
                          ? const Color(0xFFEDF6ED)
                          : const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: picked == opt.label
                            ? MethusSubpageAppBar.forestGreen
                            : const Color(0xFFE5E7EB),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          picked == opt.label
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          size: 19,
                          color: picked == opt.label
                              ? MethusSubpageAppBar.forestGreen
                              : const Color(0xFF9CA3AF),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: LatexText(
                            opt.text,
                            prefixSpan: TextSpan(
                              text: '${opt.label}. ',
                              style: TextStyle(
                                fontWeight: picked == opt.label
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: MethusSubpageAppBar.textPrimary,
                              ),
                            ),
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: MethusSubpageAppBar.textPrimary,
                              fontWeight: picked == opt.label
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildTrueFalseOptionRow(
    int questionNumber,
    ExamOption opt,
    bool? selectedValue,
  ) {
    final key = '$questionNumber';
    final labelKey = opt.label.toUpperCase();

    void pickValue(bool value) {
      if (_isSubmitting) return;
      setState(() {
        final next = Map<String, bool>.from(_trueFalseAnswers[key] ?? const {});
        next[labelKey] = value;
        _trueFalseAnswers[key] = next;
      });
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Expanded(
            child: LatexText(
              opt.text,
              prefixSpan: TextSpan(
                text: '${opt.label}. ',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: MethusSubpageAppBar.textPrimary,
                ),
              ),
              style: const TextStyle(
                color: MethusSubpageAppBar.textPrimary,
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _TrueFalseChoiceChip(
            key: ValueKey('tf_${questionNumber}_${labelKey}_true'),
            label: 'Đúng',
            selected: selectedValue == true,
            activeColor: const Color(0xFF16A34A),
            onTap: () => pickValue(true),
          ),
          const SizedBox(width: 6),
          _TrueFalseChoiceChip(
            key: ValueKey('tf_${questionNumber}_${labelKey}_false'),
            label: 'Sai',
            selected: selectedValue == false,
            activeColor: const Color(0xFFDC2626),
            onTap: () => pickValue(false),
          ),
        ],
      ),
    );
  }
}

class _TrueFalseChoiceChip extends StatelessWidget {
  const _TrueFalseChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? activeColor : MethusSubpageAppBar.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : MethusSubpageAppBar.textPrimary,
          ),
        ),
      ),
    );
  }
}
