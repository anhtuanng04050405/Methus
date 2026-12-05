import 'dart:async';

import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/exam/student_exam_interview_screen.dart';
import 'package:demo_app/screen/student/exam/student_exam_result_screen.dart';
import 'package:demo_app/screen/student/exam/student_exam_taking_screen.dart';
import 'package:demo_app/screen/student/exam/student_interview_review_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình chi tiết lớp học của Sinh viên (`/sv/lop`):
/// - Sắp xếp kíp thi / bài tập theo `created_at` tăng dần và đánh số `1, 2, 3...` giống Giảng viên.
/// - Quản lý 3 trạng thái bài làm:
///   1. `Chưa tham gia làm bài` -> nút **Làm bài** (chỉ mở trong thời gian kíp thi).
///   2. `Chưa làm xong vấn đáp` -> ẩn điểm bài làm, hiện nút **Làm vấn đáp**.
///   3. `Đã hoàn thành` -> hiện điểm bài thi & điểm vấn đáp, hiện nút **Xem bài làm**.
class StudentClassDetailScreen extends StatefulWidget {
  const StudentClassDetailScreen({
    super.key,
    required this.classModel,
    required this.studentProfile,
    this.assignmentsService,
    this.submissionsService,
  });

  final ClassModel classModel;
  final UserProfile studentProfile;
  final AssignmentsService? assignmentsService;
  final SubmissionsService? submissionsService;

  @override
  State<StudentClassDetailScreen> createState() =>
      _StudentClassDetailScreenState();
}

class _StudentClassDetailScreenState extends State<StudentClassDetailScreen> {
  late final AssignmentsService _assignmentsService;
  late final SubmissionsService _submissionsService;
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);

  List<AssignmentModel> _assignments = [];
  Map<String, SubmissionModel> _submissionsByAssignment = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _assignmentsService = widget.assignmentsService ?? AssignmentsService();
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    unawaited(_loadData());
  }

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

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _assignmentsService.getByClass(widget.classModel.id),
        _submissionsService.getByStudent(widget.studentProfile.id),
      ]);
      if (!mounted) return;
      final assignments = sortAssignmentsByCreatedAt(
        results[0] as List<AssignmentModel>,
      );
      final submissions = results[1] as List<SubmissionModel>;
      setState(() {
        _assignments = assignments;
        _submissionsByAssignment = {
          for (final sub in submissions) sub.assignmentId: sub,
        };
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _openInterviewScreen(
    AssignmentModel assignment,
    SubmissionModel sub,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentExamInterviewScreen(
          assignment: assignment,
          submission: sub,
          submissionsService: _submissionsService,
        ),
      ),
    );
    if (mounted) {
      await _loadData();
    }
  }

  void _openResultScreen(
    AssignmentModel assignment,
    AssignmentExamConfig config,
    SubmissionModel sub,
  ) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StudentExamResultScreen(
            assignment: assignment,
            examConfig: config,
            submission: sub,
          ),
        ),
      ),
    );
  }

  void _openInterviewReviewScreen(
    AssignmentModel assignment,
    SubmissionModel sub,
  ) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StudentInterviewReviewScreen(
            assignment: assignment,
            submission: sub,
          ),
        ),
      ),
    );
  }

  Future<void> _startExamAttempt(
    AssignmentModel assignment,
    AssignmentExamConfig config,
  ) async {
    final existing = _submissionsByAssignment[assignment.id];
    if (existing != null) {
      final quiz = StudentQuizSubmissionData.resolveFromSubmission(existing);
      if (quiz?.interviewCompleted == true) {
        _openResultScreen(assignment, config, existing);
      } else {
        await _openInterviewScreen(assignment, existing);
      }
      return;
    }

    final now = DateTime.now();
    final windowStatus = config.windowStatusAt(now);
    if (windowStatus != ExamWindowStatus.open) {
      final reason = switch (windowStatus) {
        ExamWindowStatus.notScheduled =>
          'Giảng viên chưa mở thời gian kíp thi cho bài này.',
        ExamWindowStatus.upcoming =>
          'Chưa đến thời gian mở kíp thi (mở lúc ${formatDateTimeVi(config.openAt)}).',
        ExamWindowStatus.closed =>
          'Kíp thi đã đóng lúc ${formatDateTimeVi(config.closeAt)}. Bạn không thể làm bài.',
        ExamWindowStatus.open => '',
      };
      showErrorMessageSnackBar(context, reason);
      return;
    }

    if (!config.hasQuestions) {
      showErrorMessageSnackBar(
        context,
        'Giảng viên chưa tải đề câu hỏi cho kíp thi này.',
      );
      return;
    }

    final confirmed = await _showStartExamConfirmationDialog(
      assignment,
      config,
    );
    if (confirmed != true || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentExamTakingScreen(
          assignment: assignment,
          examConfig: config,
          studentProfile: widget.studentProfile,
          submissionsService: _submissionsService,
          onInterviewCompleted: () {
            if (mounted) unawaited(_loadData());
          },
        ),
      ),
    );

    if (mounted) {
      await _loadData();
    }
  }

  Future<bool?> _showStartExamConfirmationDialog(
    AssignmentModel assignment,
    AssignmentExamConfig config,
  ) {
    final student = widget.studentProfile;
    final cls = widget.classModel;
    final windowText = (config.openAt != null && config.closeAt != null)
        ? '${formatDateTimeVi(config.openAt)} – ${formatDateTimeVi(config.closeAt)}'
        : 'Đang mở';

    return showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text(
          'Xác nhận vào làm bài thi',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thông tin thí sinh',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: MethusSubpageAppBar.forestGreen,
                ),
              ),
              const SizedBox(height: 6),
              _buildInfoLine('Họ và tên:', student.fullName),
              _buildInfoLine('MSSV:', student.studentCodeText),
              _buildInfoLine('Email:', student.email),
              const Divider(height: 20, color: MethusSubpageAppBar.cardBorder),
              const Text(
                'Thông tin kíp thi',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: MethusSubpageAppBar.forestGreen,
                ),
              ),
              const SizedBox(height: 6),
              _buildInfoLine('Lớp học:', cls.name),
              _buildInfoLine('Kíp thi:', assignment.title),
              _buildInfoLine(
                'Số câu hỏi:',
                '${config.effectiveQuestionCount} câu',
              ),
              _buildInfoLine(
                'Thời gian làm bài:',
                '${config.effectiveDurationMinutes} phút',
              ),
              _buildInfoLine('Khung giờ:', windowText),
              _buildInfoLine('Điểm tối đa:', '${assignment.maxScore}'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: const Text(
                  'Lưu ý: Mỗi thí sinh chỉ được làm 1 lần. Sau khi nộp bài, bạn bắt buộc phải hoàn thành phần vấn đáp trước khi rời khỏi màn hình.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Huỷ'),
          ),
          TextButton(
            key: const ValueKey('confirmStartExamButton'),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: MethusSubpageAppBar.forestGreen,
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoLine(
    String label,
    String value, {
    Color? valueColor,
    FontWeight? valueWeight,
  }) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: MethusSubpageAppBar.textPrimary,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: valueColor ?? MethusSubpageAppBar.textPrimary,
              fontWeight: valueWeight ?? FontWeight.w400,
            ),
          ),
        ],
      ),
      style: const TextStyle(fontSize: 13, height: 1.4),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cls = widget.classModel;
    final subtitleText =
        '${cls.name} • HK ${cls.semester}${cls.course != null ? ' • ${cls.course!.name}' : ''}';

    return Scaffold(
      backgroundColor: MethusSubpageAppBar.bgSurface,
      appBar: MethusSubpageAppBar(
        title: cls.codeLabel,
        subtitle: subtitleText,
        scrollProgress: _scrollProgress,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _assignments.isEmpty
          ? const Center(child: Text('Lớp học chưa có kíp thi / bài tập nào.'))
          : NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: RefreshIndicator(
                onRefresh: _loadData,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _assignments.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      _buildAssignmentCard(_assignments[index], index + 1),
                ),
              ),
            ),
    );
  }

  Widget _buildAssignmentCard(AssignmentModel assignment, int orderNumber) {
    final config = AssignmentExamConfig.fromAssignment(assignment);
    final sub = _submissionsByAssignment[assignment.id];
    final quizData = sub == null
        ? null
        : StudentQuizSubmissionData.resolveFromSubmission(sub);
    final interviewCompleted = quizData?.interviewCompleted == true;

    final now = DateTime.now();
    final windowStatus = config.windowStatusAt(now);
    final canStart =
        sub == null &&
        windowStatus == ExamWindowStatus.open &&
        config.hasQuestions;

    final effectiveScore = sub == null
        ? null
        : resolveSubmissionScore(
            sub,
            config,
            maxScore: assignment.maxScore,
          );

    final String statusText;
    final Color statusColor;
    if (sub == null) {
      statusText = 'Chưa tham gia làm bài';
      statusColor = MethusSubpageAppBar.textMuted;
    } else if (!interviewCompleted) {
      statusText = 'Chưa làm xong vấn đáp';
      statusColor = const Color(0xFFB45309);
    } else {
      statusText = 'Đã hoàn thành';
      statusColor = const Color(0xFF15803D);
    }

    final String yourScoreText;
    final Color yourScoreColor;
    if (sub == null) {
      yourScoreText = 'Chưa có';
      yourScoreColor = MethusSubpageAppBar.textMuted;
    } else if (!interviewCompleted) {
      yourScoreText = 'Bạn chỉ có thể xem khi làm xong vấn đáp';
      yourScoreColor = const Color(0xFFB45309);
    } else {
      yourScoreText = effectiveScore != null
          ? '$effectiveScore/${assignment.maxScore}'
          : 'Chờ chấm';
      yourScoreColor = const Color(0xFF15803D);
    }

    final String interviewScoreText;
    final Color interviewScoreColor;
    if (sub == null || !interviewCompleted) {
      interviewScoreText = 'Bạn chưa làm vấn đáp';
      interviewScoreColor = MethusSubpageAppBar.textMuted;
    } else if (quizData?.interviewScore != null) {
      interviewScoreText =
          '${quizData!.interviewScore}/${assignment.maxScore}';
      interviewScoreColor = const Color(0xFF15803D);
    } else {
      interviewScoreText = 'Chờ AI chấm';
      interviewScoreColor = MethusSubpageAppBar.forestGreen;
    }

    final scheduleText = config.hasFullWindow
        ? '${formatDateTimeVi(config.openAt)} - ${formatDateTimeVi(config.closeAt)}'
        : (assignment.dueDate != null
              ? formatDateTimeVi(assignment.dueDate)
              : 'Chưa đặt lịch');

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: CircleAvatar(child: Text('$orderNumber')),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    assignment.title,
                    style: const TextStyle(
                      color: MethusSubpageAppBar.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildInfoLine(
                    'Trạng thái bài làm:',
                    statusText,
                    valueColor: statusColor,
                    valueWeight: FontWeight.w600,
                  ),
                  _buildInfoLine(
                    'Điểm của bạn:',
                    yourScoreText,
                    valueColor: yourScoreColor,
                    valueWeight: interviewCompleted
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                  _buildInfoLine(
                    'Điểm vấn đáp:',
                    interviewScoreText,
                    valueColor: interviewScoreColor,
                    valueWeight: interviewCompleted
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                  _buildInfoLine('Số câu hỏi:', '${config.questions.length}'),
                  _buildInfoLine('Kíp thi:', scheduleText),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: sub == null
                        ? FilledButton.icon(
                            onPressed: canStart
                                ? () => _startExamAttempt(assignment, config)
                                : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: MethusSubpageAppBar.forestGreen,
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 18,
                            ),
                            label: const Text('Làm bài'),
                          )
                        : (!interviewCompleted
                              ? FilledButton.icon(
                                  onPressed: () =>
                                      _openInterviewScreen(assignment, sub),
                                  style: FilledButton.styleFrom(
                                    backgroundColor:
                                        MethusSubpageAppBar.forestGreen,
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(
                                    Icons.psychology_alt_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Làm vấn đáp'),
                                )
                              : Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.end,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          _openInterviewReviewScreen(
                                            assignment,
                                            sub,
                                          ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            MethusSubpageAppBar.forestGreen,
                                        side: const BorderSide(
                                          color: MethusSubpageAppBar.cardBorder,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      icon: const Icon(
                                        Icons.psychology_alt_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Xem lại vấn đáp'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _openResultScreen(
                                        assignment,
                                        config,
                                        sub,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            MethusSubpageAppBar.forestGreen,
                                        side: const BorderSide(
                                          color: MethusSubpageAppBar.cardBorder,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      icon: const Icon(
                                        Icons.visibility_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Xem bài làm'),
                                    ),
                                  ],
                                )),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
