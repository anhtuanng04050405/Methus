import 'dart:async';

import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/wrong_questions/student_class_wrong_assignments_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Màn hình tab Câu sai của Sinh viên (`/sv/cau-sai`):
/// - Cấp 1: Danh sách các lớp học mà sinh viên đang tham gia kèm thống kê câu sai.
/// - Cấp 2: Bấm vào từng lớp để xem các bài tập trong lớp.
/// - Cấp 3: Bấm vào từng bài để render các câu đã làm sai.
class StudentWrongQuestionsView extends StatefulWidget {
  const StudentWrongQuestionsView({
    super.key,
    required this.studentProfile,
    required this.enrollments,
    required this.isLoadingClasses,
    required this.onRefreshClasses,
    this.assignmentsService,
    this.submissionsService,
  });

  final UserProfile studentProfile;
  final List<ClassStudentModel> enrollments;
  final bool isLoadingClasses;
  final Future<void> Function() onRefreshClasses;
  final AssignmentsService? assignmentsService;
  final SubmissionsService? submissionsService;

  @override
  State<StudentWrongQuestionsView> createState() =>
      _StudentWrongQuestionsViewState();
}

class _StudentWrongQuestionsViewState extends State<StudentWrongQuestionsView> {
  static const _studentGreen = Color(0xFF16A34A);

  late final AssignmentsService _assignmentsService;
  late final SubmissionsService _submissionsService;

  Map<String, _ClassWrongSummary> _summaryByClass = {};
  bool _isLoadingSummary = false;
  String? _summaryError;

  @override
  void initState() {
    super.initState();
    _assignmentsService = widget.assignmentsService ?? AssignmentsService();
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    unawaited(_loadSummary());
  }

  @override
  void didUpdateWidget(covariant StudentWrongQuestionsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldIds = oldWidget.enrollments.map((e) => e.classId).toList();
    final newIds = widget.enrollments.map((e) => e.classId).toList();
    if (!listEquals(oldIds, newIds) ||
        (oldWidget.isLoadingClasses && !widget.isLoadingClasses)) {
      unawaited(_loadSummary());
    }
  }

  Future<void> _refreshAll() async {
    await widget.onRefreshClasses();
    if (mounted) {
      await _loadSummary();
    }
  }

  Future<void> _loadSummary() async {
    final classIds = widget.enrollments
        .where((e) => e.classInfo != null)
        .map((e) => e.classInfo!.id)
        .toSet()
        .toList();

    if (classIds.isEmpty) {
      if (!mounted) return;
      setState(() {
        _summaryByClass = {};
        _isLoadingSummary = false;
        _summaryError = null;
      });
      return;
    }

    setState(() {
      _isLoadingSummary = true;
      _summaryError = null;
    });

    try {
      final results = await Future.wait([
        _assignmentsService.getByClasses(classIds),
        _submissionsService.getByStudent(widget.studentProfile.id),
      ]);
      if (!mounted) return;

      final assignments = results[0] as List<AssignmentModel>;
      final submissions = results[1] as List<SubmissionModel>;
      final subByAssignment = {
        for (final s in submissions) s.assignmentId: s,
      };

      final stats = <String, _ClassWrongSummary>{};
      for (final cid in classIds) {
        stats[cid] = const _ClassWrongSummary();
      }

      for (final assignment in assignments) {
        final current = stats[assignment.classId];
        if (current == null) continue;
        final sub = subByAssignment[assignment.id];
        if (sub == null) {
          stats[assignment.classId] = current.copyWith(
            totalAssignments: current.totalAssignments + 1,
          );
          continue;
        }
        final quiz = StudentQuizSubmissionData.resolveFromSubmission(sub);
        final config = AssignmentExamConfig.fromAssignment(assignment);
        if (quiz == null || !quiz.interviewCompleted) {
          stats[assignment.classId] = current.copyWith(
            totalAssignments: current.totalAssignments + 1,
            pendingInterviewCount: current.pendingInterviewCount + 1,
          );
          continue;
        }
        if (!config.hasQuestions) {
          stats[assignment.classId] = current.copyWith(
            totalAssignments: current.totalAssignments + 1,
          );
          continue;
        }
        final wrongCount = quiz.wrongQuestionsFrom(config.questions).length;
        final wrongInterviewCount = quiz.wrongInterviewRecords.length;
        final hasAnyWrong = wrongCount > 0 || wrongInterviewCount > 0;
        stats[assignment.classId] = current.copyWith(
          totalAssignments: current.totalAssignments + 1,
          completedQuizCount: current.completedQuizCount + 1,
          assignmentsWithWrongCount:
              current.assignmentsWithWrongCount + (hasAnyWrong ? 1 : 0),
          totalWrongQuestions: current.totalWrongQuestions + wrongCount,
          totalWrongInterviewQuestions:
              current.totalWrongInterviewQuestions + wrongInterviewCount,
        );
      }

      setState(() {
        _summaryByClass = stats;
        _isLoadingSummary = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingSummary = false;
        _summaryError = '$error';
      });
    }
  }

  Widget _infoLine(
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
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: valueColor,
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
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
        children: [
          Text(
            'Câu sai theo lớp học',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ..._buildClassCards(context),
        ],
      ),
    );
  }

  List<Widget> _buildClassCards(BuildContext context) {
    if (widget.isLoadingClasses) {
      return const [
        Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: CircularProgressIndicator(),
          ),
        ),
      ];
    }

    final validEnrollments = widget.enrollments
        .where((e) => e.classInfo != null)
        .toList();

    if (validEnrollments.isEmpty) {
      return const [
        Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Bạn chưa tham gia lớp học nào nên chưa có dữ liệu câu sai.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ];
    }

    return validEnrollments.asMap().entries.map((entry) {
      final orderNumber = entry.key + 1;
      final cls = entry.value.classInfo!;
      final courseName = cls.course?.name.trim() ?? '';
      final titleText = courseName.isNotEmpty ? courseName : cls.name;
      final hasRoom = cls.room != null && cls.room!.trim().isNotEmpty;
      final summary = _summaryByClass[cls.id];

      final String wrongSummaryText;
      final Color wrongSummaryColor;
      if (_isLoadingSummary && summary == null) {
        wrongSummaryText = 'Đang tổng hợp...';
        wrongSummaryColor = MethusSubpageAppBar.textMuted;
      } else if (_summaryError != null && summary == null) {
        wrongSummaryText = 'Nhấn để xem chi tiết';
        wrongSummaryColor = MethusSubpageAppBar.textMuted;
      } else if (summary == null) {
        wrongSummaryText = 'Chưa có bài hoàn thành';
        wrongSummaryColor = MethusSubpageAppBar.textMuted;
      } else if (summary.totalWrongQuestions > 0 ||
          summary.totalWrongInterviewQuestions > 0) {
        final totalCombined =
            summary.totalWrongQuestions + summary.totalWrongInterviewQuestions;
        wrongSummaryText =
            '$totalCombined câu sai (${summary.assignmentsWithWrongCount} bài)';
        wrongSummaryColor = const Color(0xFFB91C1C);
      } else if (summary.completedQuizCount > 0) {
        wrongSummaryText =
            'Không có câu sai (${summary.completedQuizCount} bài đã làm)';
        wrongSummaryColor = const Color(0xFF15803D);
      } else if (summary.pendingInterviewCount > 0) {
        wrongSummaryText =
            'Còn ${summary.pendingInterviewCount} bài chưa xong vấn đáp';
        wrongSummaryColor = const Color(0xFFB45309);
      } else {
        wrongSummaryText = 'Chưa có bài hoàn thành';
        wrongSummaryColor = MethusSubpageAppBar.textMuted;
      }

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            leading: CircleAvatar(
              backgroundColor: _studentGreen.withValues(alpha: 0.14),
              foregroundColor: _studentGreen,
              child: Text('$orderNumber'),
            ),
            title: Text(
              titleText,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoLine('Mã lớp:', cls.codeLabel),
                  _infoLine('Tên lớp:', cls.name),
                  _infoLine('Học kì:', cls.semester),
                  if (hasRoom) _infoLine('Phòng:', cls.room!.trim()),
                  _infoLine(
                    'Câu sai:',
                    wrongSummaryText,
                    valueColor: wrongSummaryColor,
                    valueWeight: FontWeight.w600,
                  ),
                ],
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              unawaited(
                Navigator.of(context)
                    .push(
                      MaterialPageRoute<void>(
                        builder: (_) => StudentClassWrongAssignmentsScreen(
                          classModel: cls,
                          studentProfile: widget.studentProfile,
                          assignmentsService: _assignmentsService,
                          submissionsService: _submissionsService,
                        ),
                      ),
                    )
                    .then((_) {
                      if (mounted) unawaited(_loadSummary());
                    }),
              );
            },
          ),
        ),
      );
    }).toList();
  }
}

class _ClassWrongSummary {
  const _ClassWrongSummary({
    this.totalAssignments = 0,
    this.completedQuizCount = 0,
    this.assignmentsWithWrongCount = 0,
    this.totalWrongQuestions = 0,
    this.totalWrongInterviewQuestions = 0,
    this.pendingInterviewCount = 0,
  });

  final int totalAssignments;
  final int completedQuizCount;
  final int assignmentsWithWrongCount;
  final int totalWrongQuestions;
  final int totalWrongInterviewQuestions;
  final int pendingInterviewCount;

  _ClassWrongSummary copyWith({
    int? totalAssignments,
    int? completedQuizCount,
    int? assignmentsWithWrongCount,
    int? totalWrongQuestions,
    int? totalWrongInterviewQuestions,
    int? pendingInterviewCount,
  }) {
    return _ClassWrongSummary(
      totalAssignments: totalAssignments ?? this.totalAssignments,
      completedQuizCount: completedQuizCount ?? this.completedQuizCount,
      assignmentsWithWrongCount:
          assignmentsWithWrongCount ?? this.assignmentsWithWrongCount,
      totalWrongQuestions: totalWrongQuestions ?? this.totalWrongQuestions,
      totalWrongInterviewQuestions:
          totalWrongInterviewQuestions ?? this.totalWrongInterviewQuestions,
      pendingInterviewCount:
          pendingInterviewCount ?? this.pendingInterviewCount,
    );
  }
}
