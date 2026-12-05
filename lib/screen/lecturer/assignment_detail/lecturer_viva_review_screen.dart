import 'dart:async';

import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/screen/student/exam/viva_review_widgets.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/services/viva_answers_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình Giảng viên xem lại bài làm vấn đáp của học sinh và chấm điểm/nhận xét vấn đáp.
class LecturerVivaReviewScreen extends StatefulWidget {
  const LecturerVivaReviewScreen({
    super.key,
    required this.assignment,
    required this.submission,
    this.submissionsService,
    this.vivaAnswersService,
  });

  final AssignmentModel assignment;
  final SubmissionModel submission;
  final SubmissionsService? submissionsService;
  final VivaAnswersService? vivaAnswersService;

  @override
  State<LecturerVivaReviewScreen> createState() =>
      _LecturerVivaReviewScreenState();
}

class _LecturerVivaReviewScreenState extends State<LecturerVivaReviewScreen> {
  late final SubmissionsService _submissionsService;
  late final VivaAnswersService _vivaAnswersService;
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);

  late SubmissionModel _submission;
  List<VivaQuestionRecord> _records = const [];
  bool _isLoading = true;
  bool _isSaving = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    _vivaAnswersService = widget.vivaAnswersService ?? VivaAnswersService();
    _submission = widget.submission;
    final resolved = StudentQuizSubmissionData.resolveFromSubmission(_submission);
    _records = resolved?.vivaRecords ?? const [];
    unawaited(_loadLatest());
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

  Future<void> _loadLatest() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _submissionsService.getById(_submission.id),
        _vivaAnswersService.getBySubmission(_submission.id),
      ]);
      if (!mounted) return;
      final latestSub = results[0] as SubmissionModel?;
      final sqlRecords = results[1] as List<VivaQuestionRecord>;
      setState(() {
        if (latestSub != null) _submission = latestSub;
        final resolved = StudentQuizSubmissionData.resolveFromSubmission(
          _submission,
        );
        _records = sqlRecords.isNotEmpty
            ? sqlRecords
            : (resolved?.vivaRecords ?? const []);
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _editVivaScore() async {
    final resolved = StudentQuizSubmissionData.resolveFromSubmission(_submission);
    final scoreCtrl = TextEditingController(
      text: resolved?.vivaScore?.toString() ?? '',
    );
    final formKey = GlobalKey<FormState>();

    final newScore = await showDialog<double>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Chấm điểm vấn đáp'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: scoreCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Điểm vấn đáp (tối đa ${widget.assignment.maxScore})',
            ),
            validator: (v) {
              final n = double.tryParse((v ?? '').trim());
              if (n == null || n < 0 || n > widget.assignment.maxScore) {
                return 'Nhập điểm từ 0 đến ${widget.assignment.maxScore}';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(dialogCtx).pop(
                  double.parse(scoreCtrl.text.trim()),
                );
              }
            },
            child: const Text('Lưu điểm'),
          ),
        ],
      ),
    );
    scoreCtrl.dispose();

    if (newScore == null || !mounted) return;
    setState(() => _isSaving = true);
    try {
      final base = resolved ?? const StudentQuizSubmissionData(answers: {});
      final updatedData = base.copyWith(
        vivaCompleted: true,
        vivaScore: newScore,
        vivaRecords: _records,
      );
      final updated = await _submissionsService.update(
        _submission.id,
        content: updatedData.encodeContent(),
        vivaCompleted: true,
        vivaScore: newScore,
      );
      if (!mounted) return;
      setState(() {
        _submission = updated;
        _isSaving = false;
        _changed = true;
      });
      showInfoSnackBar(context, 'Đã lưu điểm vấn đáp.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _reviewSingleVivaRecord(VivaQuestionRecord record) async {
    bool? isCorrectDraft = record.isCorrect;
    final expectedCtrl = TextEditingController(
      text: record.expectedAnswer ?? '',
    );
    final feedbackCtrl = TextEditingController(
      text: record.lecturerFeedback ?? '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Đánh giá câu vấn đáp ${record.number}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.question,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Đúng'),
                      selected: isCorrectDraft == true,
                      onSelected: (_) =>
                          setDialogState(() => isCorrectDraft = true),
                    ),
                    ChoiceChip(
                      label: const Text('Sai'),
                      selected: isCorrectDraft == false,
                      onSelected: (_) =>
                          setDialogState(() => isCorrectDraft = false),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: expectedCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Đáp án / Gợi ý chuẩn (tuỳ chọn)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: feedbackCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Nhận xét của giảng viên (tuỳ chọn)',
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
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    final nextExpected = expectedCtrl.text.trim();
    final nextFeedback = feedbackCtrl.text.trim();
    expectedCtrl.dispose();
    feedbackCtrl.dispose();

    if (saved != true || !mounted) return;
    setState(() => _isSaving = true);
    try {
      await _vivaAnswersService.reviewAnswer(
        submissionId: _submission.id,
        questionNumber: record.number,
        questionText: record.question,
        isCorrect: isCorrectDraft,
        expectedAnswer: nextExpected,
        lecturerFeedback: nextFeedback,
      );

      final nextRecords = _records
          .map(
            (r) => r.number == record.number
                ? r.copyWith(
                    isCorrect: isCorrectDraft,
                    clearIsCorrect: isCorrectDraft == null,
                    expectedAnswer: nextExpected.isEmpty ? null : nextExpected,
                    lecturerFeedback:
                        nextFeedback.isEmpty ? null : nextFeedback,
                  )
                : r,
          )
          .toList();

      final resolved =
          StudentQuizSubmissionData.resolveFromSubmission(_submission) ??
          const StudentQuizSubmissionData(answers: {});
      final updatedData = resolved.copyWith(vivaRecords: nextRecords);
      final updatedSub = await _submissionsService.update(
        _submission.id,
        content: updatedData.encodeContent(),
      );
      if (!mounted) return;
      setState(() {
        _submission = updatedSub;
        _records = nextRecords;
        _isSaving = false;
        _changed = true;
      });
      showInfoSnackBar(context, 'Đã lưu đánh giá câu vấn đáp.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showErrorMessageSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final studentName = _submission.student?.fullName ?? 'Học sinh';
    final studentCode = _submission.student?.studentCodeText ?? 'N/A';
    final resolved = StudentQuizSubmissionData.resolveFromSubmission(_submission);
    final vivaCompleted = resolved?.vivaCompleted == true;
    final vivaScore = resolved?.vivaScore;
    final completedAt = resolved?.vivaCompletedAt;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {},
      child: Scaffold(
        backgroundColor: MethusSubpageAppBar.bgSurface,
        appBar: MethusSubpageAppBar(
          title: 'Bài làm vấn đáp',
          subtitle: '$studentName • MSSV: $studentCode',
          scrollProgress: _scrollProgress,
          onBack: () => Navigator.of(context).pop(_changed),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : NotificationListener<ScrollNotification>(
                onNotification: _handleScrollNotification,
                child: RefreshIndicator(
                  onRefresh: _loadLatest,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: MethusSubpageAppBar.cardBorder,
                          ),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        studentName,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color:
                                              MethusSubpageAppBar.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Bài tập: ${widget.assignment.title}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: MethusSubpageAppBar.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: vivaCompleted
                                        ? const Color(0xFFDCFCE7)
                                        : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    vivaCompleted
                                        ? 'Đã hoàn thành'
                                        : 'Chưa hoàn thành',
                                    style: TextStyle(
                                      color: vivaCompleted
                                          ? const Color(0xFF15803D)
                                          : const Color(0xFFB45309),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Điểm vấn đáp: ${vivaScore != null ? '$vivaScore/${widget.assignment.maxScore}' : 'Chưa chấm'}',
                                    style: const TextStyle(
                                      color: MethusSubpageAppBar.forestGreen,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                                FilledButton.tonalIcon(
                                  onPressed: _isSaving ? null : _editVivaScore,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFEDF6ED),
                                    foregroundColor:
                                        MethusSubpageAppBar.forestGreen,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(
                                    Icons.edit_note_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Chấm vấn đáp'),
                                ),
                              ],
                            ),
                            if (completedAt != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Hoàn thành lúc: ${formatDateTimeVi(completedAt)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: MethusSubpageAppBar.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      AiEvaluationCard(
                        aiSummary: resolved?.vivaAiSummary,
                        description:
                            'Đang phát triển — Đánh giá tự động của AI cho bài làm vấn đáp sẽ hiển thị tại đây.',
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Chi tiết bài làm vấn đáp (${_records.length})',
                        style: const TextStyle(
                          color: MethusSubpageAppBar.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_records.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: MethusSubpageAppBar.cardBorder,
                            ),
                          ),
                          child: Text(
                            vivaCompleted
                                ? 'Học sinh đã hoàn thành lượt vấn đáp nhưng chưa có câu trả lời chi tiết nào được ghi lại.'
                                : 'Học sinh chưa hoàn thành phần vấn đáp.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: MethusSubpageAppBar.textMuted,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                        )
                      else
                        for (final record in _records)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              VivaQuestionReviewCard(record: record),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: TextButton.icon(
                                    onPressed: _isSaving
                                        ? null
                                        : () => _reviewSingleVivaRecord(record),
                                    icon: const Icon(
                                      Icons.rate_review_outlined,
                                      size: 17,
                                    ),
                                    label: const Text(
                                      'Đánh giá / Nhận xét câu này',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
