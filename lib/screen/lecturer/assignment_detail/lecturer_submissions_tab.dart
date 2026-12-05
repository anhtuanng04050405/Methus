import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:demo_app/widgets/latex_text.dart';
import 'package:flutter/material.dart';

/// Tab "Bài nộp của học sinh" trên màn hình chi tiết kíp thi của Giảng viên.
class LecturerSubmissionsTab extends StatelessWidget {
  const LecturerSubmissionsTab({
    super.key,
    required this.assignment,
    required this.examConfig,
    required this.submissions,
    required this.isLoading,
    required this.onRefresh,
    required this.onOpenDetail,
    required this.onOpenInterviewReview,
    required this.onGrade,
  });

  final AssignmentModel assignment;
  final AssignmentExamConfig examConfig;
  final List<SubmissionModel> submissions;
  final bool isLoading;
  final Future<void> Function() onRefresh;
  final ValueChanged<SubmissionModel> onOpenDetail;
  final ValueChanged<SubmissionModel> onOpenInterviewReview;
  final void Function(SubmissionModel sub, {double? suggestedScore}) onGrade;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final scoredCount = submissions
        .where(
          (s) =>
              resolveSubmissionScore(
                s,
                examConfig,
                maxScore: assignment.maxScore,
              ) !=
              null,
        )
        .length;
    final unscoredCount = submissions.length - scoredCount;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MethusSubpageAppBar.cardBorder),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryCountItem(
                    label: 'Tổng bài nộp',
                    value: '${submissions.length}',
                    color: MethusSubpageAppBar.forestGreen,
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: MethusSubpageAppBar.cardBorder,
                ),
                Expanded(
                  child: _SummaryCountItem(
                    label: 'Đã có điểm',
                    value: '$scoredCount',
                    color: const Color(0xFF15803D),
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: MethusSubpageAppBar.cardBorder,
                ),
                Expanded(
                  child: _SummaryCountItem(
                    label: 'Chờ chấm',
                    value: '$unscoredCount',
                    color: const Color(0xFFB45309),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (submissions.isEmpty)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: MethusSubpageAppBar.cardBorder),
              ),
              padding: const EdgeInsets.all(28),
              child: const Text(
                'Chưa có học sinh nào nộp bài trong kíp thi này.',
                textAlign: TextAlign.center,
                style: TextStyle(color: MethusSubpageAppBar.textMuted),
              ),
            )
          else
            ...submissions.map(_buildSubmissionCard),
        ],
      ),
    );
  }

  Widget _buildSubmissionCard(SubmissionModel sub) {
    final studentName = sub.student?.fullName ?? 'Học sinh';
    final studentCode = sub.student?.studentCodeText ?? 'N/A';
    final quizData = StudentQuizSubmissionData.resolveFromSubmission(sub);
    final examQuestions = examConfig.resolveQuestionsForSubmission(quizData);
    final eval = quizData?.evaluate(
      examQuestions,
      maxScore: assignment.maxScore,
    );
    final effectiveScore = resolveSubmissionScore(
      sub,
      examConfig,
      maxScore: assignment.maxScore,
    );
    final interviewCompleted = quizData?.interviewCompleted == true;
    final interviewScore = quizData?.interviewScore;
    final interviewCount = quizData?.interviewRecords.length ?? 0;

    String workPreview;
    if (quizData != null && eval != null && eval.totalQuestions > 0) {
      final submitTag = quizData.leftScreenAutoSubmit
          ? ' (Tự nộp do thoát màn hình)'
          : (quizData.autoSubmitted ? ' (Tự thu khi hết giờ)' : '');
      workPreview =
          'Bài thi: chọn ${eval.answeredCount}/${eval.totalQuestions} câu • '
          'Đúng ${eval.correctCount}/${eval.totalQuestions} câu$submitTag';
    } else if (quizData != null) {
      workPreview =
          'Đã nộp ${quizData.answers.length + quizData.trueFalseAnswers.length} câu trả lời';
    } else if (sub.content != null && sub.content!.trim().isNotEmpty) {
      workPreview = 'Bài làm: ${sub.content!.trim()}';
    } else if (sub.fileUrl != null && sub.fileUrl!.trim().isNotEmpty) {
      workPreview = 'Tệp đính kèm: ${sub.fileUrl!.trim()}';
    } else {
      workPreview = 'Không có nội dung hiển thị.';
    }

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
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: const Color(0xFFEDF6ED),
                child: Text(
                  studentName.trim().isNotEmpty
                      ? studentName.trim()[0].toUpperCase()
                      : 'S',
                  style: const TextStyle(
                    color: MethusSubpageAppBar.forestGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      studentName,
                      style: const TextStyle(
                        color: MethusSubpageAppBar.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      'MSSV: $studentCode • Nộp lúc ${formatDateTimeVi(sub.submittedAt)}',
                      style: const TextStyle(
                        color: MethusSubpageAppBar.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: effectiveScore != null
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  effectiveScore != null
                      ? '$effectiveScore/${assignment.maxScore}'
                      : 'Chưa chấm',
                  style: TextStyle(
                    color: effectiveScore != null
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB45309),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            workPreview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: MethusSubpageAppBar.textPrimary,
              fontSize: 13,
              height: 1.35,
            ),
          ),
          if (sub.feedback != null && sub.feedback!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Nhận xét: ${sub.feedback!.trim()}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MethusSubpageAppBar.textMuted,
                fontSize: 12.5,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            interviewCompleted
                ? 'Vấn đáp: Đã hoàn thành'
                      '${interviewScore != null ? ' • Điểm: $interviewScore/${assignment.maxScore}' : ''}'
                      '${interviewCount > 0 ? ' ($interviewCount câu)' : ''}'
                : 'Vấn đáp: Chưa hoàn thành',
            style: TextStyle(
              color: interviewCompleted
                  ? const Color(0xFF15803D)
                  : const Color(0xFFB45309),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () => onOpenInterviewReview(sub),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MethusSubpageAppBar.forestGreen,
                    side: const BorderSide(
                      color: MethusSubpageAppBar.cardBorder,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.psychology_alt_outlined, size: 17),
                  label: const Text('Xem vấn đáp'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onOpenDetail(sub),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MethusSubpageAppBar.forestGreen,
                    side: const BorderSide(
                      color: MethusSubpageAppBar.cardBorder,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: const Text('Xem bài làm'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => onGrade(sub, suggestedScore: eval?.autoScore),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFEDF6ED),
                    foregroundColor: MethusSubpageAppBar.forestGreen,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Nhận xét / Điểm'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCountItem extends StatelessWidget {
  const _SummaryCountItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: MethusSubpageAppBar.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Bảng xem chi tiết bài làm của học sinh dành cho Giảng viên.
class StudentSubmissionDetailSheet extends StatelessWidget {
  const StudentSubmissionDetailSheet({
    super.key,
    required this.assignment,
    required this.examConfig,
    required this.submission,
    required this.quizData,
    required this.evaluation,
  });

  final AssignmentModel assignment;
  final AssignmentExamConfig examConfig;
  final SubmissionModel submission;
  final StudentQuizSubmissionData? quizData;
  final QuizEvaluationResult? evaluation;

  @override
  Widget build(BuildContext context) {
    final studentName = submission.student?.fullName ?? 'Học sinh';
    final studentCode = submission.student?.studentCodeText ?? 'N/A';
    final questions = examConfig.resolveQuestionsForSubmission(quizData);
    final effectiveScore = resolveSubmissionScore(
      submission,
      examConfig,
      maxScore: assignment.maxScore,
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bài làm: $studentName',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: MethusSubpageAppBar.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'MSSV: $studentCode • Nộp lúc ${formatDateTimeVi(submission.submittedAt)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: MethusSubpageAppBar.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: MethusSubpageAppBar.forestGreen,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.grade_outlined, size: 18),
                    label: const Text('Nhận xét / Điểm'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    if (effectiveScore != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDF6ED),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFB7D8BA)),
                        ),
                        child: Text(
                          evaluation != null && evaluation!.totalQuestions > 0
                              ? 'Điểm chấm tự động: $effectiveScore/${assignment.maxScore} '
                                    '(Đúng ${evaluation!.correctCount}/${evaluation!.totalQuestions} câu)'
                              : 'Điểm hiện tại: $effectiveScore/${assignment.maxScore}',
                          style: const TextStyle(
                            color: MethusSubpageAppBar.forestGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (quizData != null && questions.isNotEmpty)
                      for (var i = 0; i < questions.length; i++)
                        _buildQuestionReviewItem(
                          questions[i],
                          displayNumber: i + 1,
                          selectedLabel: quizData!.selectedFor(
                            questions[i].number,
                          ),
                          trueFalseSelections: quizData!.trueFalseFor(
                            questions[i].number,
                          ),
                        )
                    else ...[
                      if (submission.content != null &&
                          submission.content!.trim().isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: MethusSubpageAppBar.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Nội dung bài nộp:',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              SelectableText(submission.content!.trim()),
                            ],
                          ),
                        ),
                      if (submission.fileUrl != null &&
                          submission.fileUrl!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: MethusSubpageAppBar.cardBorder,
                            ),
                          ),
                          child: SelectableText(
                            'Tệp đính kèm: ${submission.fileUrl!.trim()}',
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuestionReviewItem(
    ExamQuestion q, {
    int? displayNumber,
    String? selectedLabel,
    Map<String, bool>? trueFalseSelections,
  }) {
    final shownNum = displayNumber ?? q.number;
    if (q.isTrueFalse) {
      var matchedCount = 0;
      var answeredCount = 0;
      for (final opt in q.options) {
        final pick = trueFalseSelections?[opt.label.toUpperCase()];
        if (pick != null) {
          answeredCount++;
          if (pick == opt.isCorrect) matchedCount++;
        }
      }
      final allRight =
          q.options.isNotEmpty && matchedCount == q.options.length;
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: MethusSubpageAppBar.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: LatexText(
                    q.question,
                    prefixSpan: TextSpan(
                      text: 'Câu $shownNum. ',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: MethusSubpageAppBar.forestGreen,
                      ),
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      fontWeight: FontWeight.w400,
                      color: MethusSubpageAppBar.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: answeredCount == 0
                        ? const Color(0xFFF3F4F6)
                        : allRight
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    answeredCount == 0
                        ? 'Bỏ trống'
                        : 'Đúng $matchedCount/${q.options.length} ý',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: answeredCount == 0
                          ? MethusSubpageAppBar.textMuted
                          : allRight
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB91C1C),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final opt in q.options)
              Builder(
                builder: (context) {
                  final pick = trueFalseSelections?[opt.label.toUpperCase()];
                  final isMatched = pick != null && pick == opt.isCorrect;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: LatexText(
                      opt.text,
                      prefixSpan: TextSpan(
                        text: '${opt.label}. ',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      suffixSpan: TextSpan(
                        text:
                            '  [Đáp án: ${opt.isCorrect ? 'Đúng' : 'Sai'}]'
                            '${pick == null ? '  • Bỏ trống' : '  ← Học sinh: ${pick ? 'Đúng' : 'Sai'}'}',
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                        color: pick == null
                            ? MethusSubpageAppBar.textMuted
                            : (isMatched
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFB91C1C)),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      );
    }

    final picked = selectedLabel?.toUpperCase();
    final right = q.correctLabel?.toUpperCase();
    final isStudentRight = picked != null && right != null && picked == right;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MethusSubpageAppBar.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: LatexText(
                  q.question,
                  prefixSpan: TextSpan(
                    text: 'Câu $shownNum. ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: MethusSubpageAppBar.forestGreen,
                    ),
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                    color: MethusSubpageAppBar.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: picked == null
                      ? const Color(0xFFF3F4F6)
                      : isStudentRight
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  picked == null
                      ? 'Bỏ trống'
                      : (isStudentRight
                            ? 'Đúng ($picked)'
                            : 'Sai (chọn $picked)'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: picked == null
                        ? MethusSubpageAppBar.textMuted
                        : isStudentRight
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB91C1C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final opt in q.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: LatexText(
                opt.text,
                prefixSpan: TextSpan(
                  text: '${opt.label}. ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                suffixSpan: TextSpan(
                  text:
                      '${opt.isCorrect ? '  [Đáp án đúng]' : ''}'
                      '${picked == opt.label.toUpperCase() ? '  ← Học sinh chọn' : ''}',
                ),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  fontWeight:
                      (opt.isCorrect || picked == opt.label.toUpperCase())
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: opt.isCorrect
                      ? const Color(0xFF15803D)
                      : (picked == opt.label.toUpperCase()
                            ? const Color(0xFFB91C1C)
                            : const Color(0xFF374151)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hộp thoại lưu điểm / nhận xét của Giảng viên.
class GradeSubmissionDialog extends StatefulWidget {
  const GradeSubmissionDialog({
    super.key,
    required this.submission,
    required this.maxScore,
    this.suggestedScore,
  });

  final SubmissionModel submission;
  final double maxScore;
  final double? suggestedScore;

  @override
  State<GradeSubmissionDialog> createState() => _GradeSubmissionDialogState();
}

class _GradeSubmissionDialogState extends State<GradeSubmissionDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _scoreCtrl;
  late final TextEditingController _feedbackCtrl;

  @override
  void initState() {
    super.initState();
    final initialScore = widget.submission.score ?? widget.suggestedScore;
    _scoreCtrl = TextEditingController(text: initialScore?.toString() ?? '');
    _feedbackCtrl = TextEditingController(
      text: widget.submission.feedback ?? '',
    );
  }

  @override
  void dispose() {
    _scoreCtrl.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sub = widget.submission;
    return AlertDialog(
      title: Text('Chấm điểm: ${sub.student?.fullName ?? sub.studentId}'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _scoreCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Điểm (tối đa ${widget.maxScore})',
              ),
              validator: (v) {
                final n = double.tryParse(v ?? '');
                if (n == null || n < 0 || n > widget.maxScore) {
                  return 'Nhập điểm từ 0 đến ${widget.maxScore}';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _feedbackCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Nhận xét (tuỳ chọn)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.of(context).pop((
                score: double.parse(_scoreCtrl.text.trim()),
                feedback: _feedbackCtrl.text,
              ));
            }
          },
          child: const Text('Lưu điểm'),
        ),
      ],
    );
  }
}
