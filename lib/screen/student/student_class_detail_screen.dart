import 'dart:async';

import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/exam/student_exam_result_screen.dart';
import 'package:demo_app/screen/student/exam/student_exam_taking_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình chi tiết lớp học của Sinh viên (`/sv/lop`):
/// - Hiển thị danh sách kíp thi / bài tập của lớp.
/// - Chỉ cho phép nhấn "Làm bài" khi đang trong thời gian mở kíp thi và chưa nộp lần nào.
/// - Nếu đã nộp bài, chỉ cho phép nhấn "Xem bài làm" để xem điểm chấm tự động & đáp án đã chọn.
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
      final assignments = results[0] as List<AssignmentModel>;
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

  Future<void> _startExamAttempt(
    AssignmentModel assignment,
    AssignmentExamConfig config,
  ) async {
    final existing = _submissionsByAssignment[assignment.id];
    if (existing != null) {
      _openResultScreen(assignment, config, existing);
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

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentExamTakingScreen(
          assignment: assignment,
          examConfig: config,
          studentProfile: widget.studentProfile,
          submissionsService: _submissionsService,
        ),
      ),
    );

    if (mounted) {
      await _loadData();
    }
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
                      _buildAssignmentCard(_assignments[index]),
                ),
              ),
            ),
    );
  }

  Widget _buildAssignmentCard(AssignmentModel assignment) {
    final config = AssignmentExamConfig.fromAssignment(assignment);
    final sub = _submissionsByAssignment[assignment.id];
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

    final statusInfo = _buildWindowStatusChip(sub, windowStatus);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MethusSubpageAppBar.cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF6ED),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  assignment.codeLabel,
                  style: const TextStyle(
                    color: MethusSubpageAppBar.forestGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  assignment.title,
                  style: const TextStyle(
                    color: MethusSubpageAppBar.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: statusInfo.bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusInfo.label,
                  style: TextStyle(
                    color: statusInfo.fg,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (config.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              config.note,
              style: const TextStyle(color: MethusSubpageAppBar.textMuted),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            [
              'Điểm tối đa: ${assignment.maxScore}',
              if (config.hasQuestions) '${config.questions.length} câu hỏi',
              'Thời gian làm: ${config.effectiveDurationMinutes} phút',
            ].join(' • '),
            style: const TextStyle(
              color: MethusSubpageAppBar.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            config.hasFullWindow
                ? 'Mở kíp thi: ${formatDateTimeVi(config.openAt)} → ${formatDateTimeVi(config.closeAt)}'
                : 'Lịch mở kíp thi: Chưa được giảng viên mở',
            style: const TextStyle(
              color: MethusSubpageAppBar.textMuted,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  sub != null
                      ? (effectiveScore != null
                            ? 'Điểm của bạn: $effectiveScore/${assignment.maxScore} (1/1 lượt làm)'
                            : 'Đã nộp lúc ${formatDateTimeVi(sub.submittedAt)}')
                      : switch (windowStatus) {
                          ExamWindowStatus.open => config.hasQuestions
                              ? 'Chỉ được làm 1 lần duy nhất'
                              : 'Chưa có câu hỏi trong kíp thi',
                          ExamWindowStatus.upcoming =>
                            'Chưa đến giờ mở kíp thi',
                          ExamWindowStatus.closed =>
                            'Đã hết thời gian mở kíp thi',
                          ExamWindowStatus.notScheduled =>
                            'Chưa trong thời gian mở kíp thi',
                        },
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: sub != null
                        ? const Color(0xFF15803D)
                        : MethusSubpageAppBar.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (sub != null)
                OutlinedButton.icon(
                  onPressed: () => _openResultScreen(assignment, config, sub),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MethusSubpageAppBar.forestGreen,
                    side: const BorderSide(
                      color: MethusSubpageAppBar.cardBorder,
                    ),
                  ),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Xem bài làm'),
                )
              else
                FilledButton.icon(
                  onPressed: canStart
                      ? () => _startExamAttempt(assignment, config)
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: MethusSubpageAppBar.forestGreen,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 19),
                  label: const Text('Làm bài'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  ({String label, Color bg, Color fg}) _buildWindowStatusChip(
    SubmissionModel? sub,
    ExamWindowStatus status,
  ) {
    if (sub != null) {
      return (
        label: 'Đã nộp',
        bg: const Color(0xFFDCFCE7),
        fg: const Color(0xFF15803D),
      );
    }
    return switch (status) {
      ExamWindowStatus.open => (
        label: 'Đang mở',
        bg: const Color(0xFFDCFCE7),
        fg: const Color(0xFF15803D),
      ),
      ExamWindowStatus.upcoming => (
        label: 'Sắp mở',
        bg: const Color(0xFFFEF3C7),
        fg: const Color(0xFFB45309),
      ),
      ExamWindowStatus.closed => (
        label: 'Đã đóng',
        bg: const Color(0xFFFEE2E2),
        fg: const Color(0xFFB91C1C),
      ),
      ExamWindowStatus.notScheduled => (
        label: 'Chưa mở',
        bg: const Color(0xFFF3F4F6),
        fg: MethusSubpageAppBar.textMuted,
      ),
    };
  }
}
