import 'dart:async';

import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/wrong_questions/student_assignment_wrong_questions_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình danh sách các bài tập trong một lớp ở mục Câu sai (`/sv/cau-sai`).
/// Bấm vào từng bài đã hoàn thành để xem chi tiết những câu đã làm sai.
class StudentClassWrongAssignmentsScreen extends StatefulWidget {
  const StudentClassWrongAssignmentsScreen({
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
  State<StudentClassWrongAssignmentsScreen> createState() =>
      _StudentClassWrongAssignmentsScreenState();
}

class _StudentClassWrongAssignmentsScreenState
    extends State<StudentClassWrongAssignmentsScreen> {
  static const _studentGreen = Color(0xFF16A34A);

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

  void _openAssignmentWrongQuestions({
    required AssignmentModel assignment,
    required AssignmentExamConfig config,
    required SubmissionModel? sub,
    required StudentQuizSubmissionData? quizData,
  }) {
    if (sub == null) {
      showInfoSnackBar(context, 'Bạn chưa tham gia làm bài này.');
      return;
    }
    if (quizData == null || !quizData.interviewCompleted) {
      showInfoSnackBar(
        context,
        'Bạn chỉ có thể xem câu sai khi làm xong vấn đáp ở mục Lớp học.',
      );
      return;
    }
    if (!config.hasQuestions) {
      showInfoSnackBar(context, 'Bài này chưa có danh sách câu hỏi trắc nghiệm.');
      return;
    }

    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StudentAssignmentWrongQuestionsScreen(
            classModel: widget.classModel,
            assignment: assignment,
            examConfig: config,
            submission: sub,
            quizData: quizData,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cls = widget.classModel;
    final courseName = cls.course?.name.trim() ?? '';
    final titleText = courseName.isNotEmpty
        ? courseName
        : 'Mã lớp ${cls.codeLabel}';
    final subtitleText =
        'Mã lớp: ${cls.codeLabel} • ${cls.name} • HK ${cls.semester}';

    return Scaffold(
      backgroundColor: MethusSubpageAppBar.bgSurface,
      appBar: MethusSubpageAppBar(
        title: titleText,
        subtitle: subtitleText,
        scrollProgress: _scrollProgress,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _assignments.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Lớp học chưa có bài tập / kíp thi nào.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: RefreshIndicator(
                onRefresh: _loadData,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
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
    final canViewWrong =
        sub != null &&
        interviewCompleted &&
        quizData != null &&
        config.hasQuestions;

    final examQuestions = config.resolveQuestionsForSubmission(quizData);
    final wrongCount = canViewWrong
        ? quizData.wrongQuestionsFrom(examQuestions).length
        : 0;
    final totalQuestions = examQuestions.length;
    final eval = canViewWrong
        ? quizData.evaluate(examQuestions, maxScore: assignment.maxScore)
        : null;
    final effectiveScore = sub == null
        ? null
        : resolveSubmissionScore(sub, config, maxScore: assignment.maxScore);

    final String statusText;
    final Color statusColor;
    if (sub == null) {
      statusText = 'Chưa tham gia làm bài';
      statusColor = MethusSubpageAppBar.textMuted;
    } else if (!interviewCompleted) {
      statusText = 'Chưa làm xong vấn đáp';
      statusColor = const Color(0xFFB45309);
    } else if (!config.hasQuestions) {
      statusText = 'Không có câu hỏi trắc nghiệm';
      statusColor = MethusSubpageAppBar.textMuted;
    } else if (wrongCount == 0) {
      statusText = 'Không có câu sai';
      statusColor = const Color(0xFF15803D);
    } else {
      statusText = 'Sai $wrongCount/$totalQuestions câu';
      statusColor = const Color(0xFFB91C1C);
    }

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        leading: CircleAvatar(
          backgroundColor: canViewWrong && wrongCount > 0
              ? const Color(0xFFFEE2E2)
              : _studentGreen.withValues(alpha: 0.14),
          foregroundColor: canViewWrong && wrongCount > 0
              ? const Color(0xFFB91C1C)
              : _studentGreen,
          child: Text('$orderNumber'),
        ),
        title: Text(
          assignment.title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInfoLine(
                'Câu sai:',
                statusText,
                valueColor: statusColor,
                valueWeight: FontWeight.w700,
              ),
              if (sub != null && !interviewCompleted)
                _buildInfoLine(
                  'Lưu ý:',
                  'Bạn chỉ có thể xem khi làm xong vấn đáp',
                  valueColor: const Color(0xFFB45309),
                  valueWeight: FontWeight.w500,
                ),
              if (canViewWrong && eval != null) ...[
                _buildInfoLine(
                  'Vấn đáp sai:',
                  quizData.interviewRecords.isEmpty
                      ? 'Đang phát triển'
                      : (quizData.wrongInterviewRecords.isEmpty
                            ? 'Không có câu sai'
                            : 'Sai ${quizData.wrongInterviewRecords.length}/${quizData.interviewRecords.length} câu'),
                  valueColor: quizData.interviewRecords.isEmpty
                      ? const Color(0xFFB45309)
                      : (quizData.wrongInterviewRecords.isEmpty
                            ? const Color(0xFF15803D)
                            : const Color(0xFFB91C1C)),
                  valueWeight: FontWeight.w600,
                ),
                _buildInfoLine(
                  'Số câu đúng:',
                  '${eval.correctCount}/$totalQuestions',
                ),
                if (effectiveScore != null)
                  _buildInfoLine(
                    'Điểm bài thi:',
                    '$effectiveScore/${assignment.maxScore}',
                  ),
              ] else
                _buildInfoLine('Số câu hỏi:', '$totalQuestions'),
            ],
          ),
        ),
        trailing: canViewWrong
            ? const Icon(Icons.chevron_right)
            : const Icon(Icons.lock_outline, size: 18, color: Colors.black38),
        onTap: () => _openAssignmentWrongQuestions(
          assignment: assignment,
          config: config,
          sub: sub,
          quizData: quizData,
        ),
      ),
    );
  }
}
