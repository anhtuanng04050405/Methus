import 'dart:async';

import 'package:demo_app/screen/lecturer/assignment_detail/lecturer_ai_analysis_tab.dart';
import 'package:demo_app/screen/lecturer/assignment_detail/lecturer_exam_session_tab.dart';
import 'package:demo_app/screen/lecturer/assignment_detail/lecturer_interview_review_screen.dart';
import 'package:demo_app/screen/lecturer/assignment_detail/lecturer_submissions_tab.dart';
import 'package:demo_app/screen/methus_floating_nav_bar.dart';
import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/interview_answers_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_session_docx_parser.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Màn hình chi tiết bài tập / kíp thi của Giảng viên (3 tab ở Bottom Navigation Bar):
/// 1. `Kíp thi` ([LecturerExamSessionTab])
/// 2. `Bài nộp của học sinh` ([LecturerSubmissionsTab])
/// 3. `Phân tích AI` ([LecturerAiAnalysisTab])
class LecturerAssignmentDetailScreen extends StatefulWidget {
  const LecturerAssignmentDetailScreen({
    super.key,
    required this.assignment,
    this.assignmentsService,
    this.submissionsService,
    this.interviewAnswersService,
    this.onPickDocxFile,
    this.onSaveDocxTemplate,
  });

  final AssignmentModel assignment;
  final AssignmentsService? assignmentsService;
  final SubmissionsService? submissionsService;
  final InterviewAnswersService? interviewAnswersService;
  final Future<({String name, Uint8List bytes})?> Function()? onPickDocxFile;
  final Future<bool> Function(Uint8List bytes, String fileName)?
      onSaveDocxTemplate;

  static const String sampleDocxAssetPath = 'lib/assets/cauhoi_mau.docx';
  static const String sampleDocxFileName = 'cauhoi_mau.docx';

  @override
  State<LecturerAssignmentDetailScreen> createState() =>
      _LecturerAssignmentDetailScreenState();
}

class _LecturerAssignmentDetailScreenState
    extends State<LecturerAssignmentDetailScreen> {
  late final AssignmentsService _assignmentsService;
  late final SubmissionsService _submissionsService;
  late final TextEditingController _durationCtrl;
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);

  late AssignmentModel _assignment;
  late AssignmentExamConfig _examConfig;
  DateTime? _openAtDraft;
  DateTime? _closeAtDraft;

  int _selectedTab = 0;
  List<SubmissionModel> _submissions = [];
  bool _isLoadingSubmissions = true;
  bool _isSavingSchedule = false;
  bool _isImportingDocx = false;
  bool _isDownloadingTemplate = false;

  @override
  void initState() {
    super.initState();
    _assignmentsService = widget.assignmentsService ?? AssignmentsService();
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    _assignment = widget.assignment;
    _examConfig = AssignmentExamConfig.fromAssignment(_assignment);
    _openAtDraft = _examConfig.openAt;
    _closeAtDraft = _examConfig.closeAt;
    _durationCtrl = TextEditingController(
      text: (_examConfig.durationMinutes ?? 45).toString(),
    )..addListener(() {
        if (mounted) setState(() {});
      });
    unawaited(_loadSubmissions());
  }

  @override
  void dispose() {
    _durationCtrl.dispose();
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

  Future<void> _loadSubmissions() async {
    setState(() => _isLoadingSubmissions = true);
    try {
      final list = await _submissionsService.getByAssignment(_assignment.id);
      if (!mounted) return;
      setState(() {
        _submissions = list;
        _isLoadingSubmissions = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingSubmissions = false);
      showErrorMessageSnackBar(context, error);
    }
  }

  Future<DateTime?> _pickDateTime({DateTime? initial}) async {
    final now = DateTime.now();
    final base = initial ?? now;
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (pickedDate == null || !mounted) return null;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (pickedTime == null || !mounted) return null;

    return DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
  }

  Future<void> _pickOpenAt() async {
    final picked = await _pickDateTime(initial: _openAtDraft);
    if (picked == null || !mounted) return;
    setState(() => _openAtDraft = picked);
  }

  Future<void> _pickCloseAt() async {
    final mins = int.tryParse(_durationCtrl.text.trim()) ?? 45;
    final picked = await _pickDateTime(
      initial: _closeAtDraft ?? _openAtDraft?.add(Duration(minutes: mins)),
    );
    if (picked == null || !mounted) return;
    setState(() => _closeAtDraft = picked);
  }

  Future<void> _saveSchedule() async {
    if (_isSavingSchedule) return;
    final durationMins = int.tryParse(_durationCtrl.text.trim());
    if (durationMins == null || durationMins <= 0) {
      showErrorMessageSnackBar(
        context,
        'Vui lòng nhập thời gian làm bài lớn hơn 0 phút.',
      );
      return;
    }
    if ((_openAtDraft == null) != (_closeAtDraft == null)) {
      showErrorMessageSnackBar(
        context,
        'Vui lòng chọn đầy đủ cả thời gian mở ("Từ") và thời gian đóng ("Đến") của kíp thi.',
      );
      return;
    }
    if (_openAtDraft != null &&
        _closeAtDraft != null &&
        !_closeAtDraft!.isAfter(_openAtDraft!)) {
      showErrorMessageSnackBar(
        context,
        'Thời gian đóng kíp thi ("Đến") phải sau thời gian bắt đầu ("Từ").',
      );
      return;
    }

    setState(() => _isSavingSchedule = true);
    try {
      final nextConfig = AssignmentExamConfig(
        note: _examConfig.note,
        openAt: _openAtDraft,
        closeAt: _closeAtDraft,
        durationMinutes: durationMins,
        sourceFileName: _examConfig.sourceFileName,
        questions: _examConfig.questions,
      );
      final updated = await _assignmentsService.update(
        _assignment.id,
        description: nextConfig.encodeDescription(),
        questionsJson: _examConfig.questions.map((q) => q.toMap()).toList(),
        dueDate: _closeAtDraft,
        clearDueDate: _closeAtDraft == null,
      );
      if (!mounted) return;
      setState(() {
        _assignment = updated;
        _examConfig = nextConfig;
      });
      showInfoSnackBar(context, 'Đã lưu thời gian mở kíp thi & thời gian làm bài.');
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(updated);
      }
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isSavingSchedule = false);
    }
  }

  Future<void> _downloadSampleDocx() async {
    if (_isDownloadingTemplate) return;
    setState(() => _isDownloadingTemplate = true);
    try {
      final data = await DefaultAssetBundle.of(context).load(
        LecturerAssignmentDetailScreen.sampleDocxAssetPath,
      );
      final bytes = data.buffer.asUint8List();

      bool saved;
      if (widget.onSaveDocxTemplate != null) {
        saved = await widget.onSaveDocxTemplate!(
          bytes,
          LecturerAssignmentDetailScreen.sampleDocxFileName,
        );
      } else {
        final uri = await FilePicker.saveFile(
          fileName: LecturerAssignmentDetailScreen.sampleDocxFileName,
          bytes: bytes,
          mimeType:
              'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        );
        saved = uri != null;
      }

      if (mounted && saved) {
        showInfoSnackBar(
          context,
          'Đã tải file mẫu ${LecturerAssignmentDetailScreen.sampleDocxFileName}.',
        );
      }
    } catch (error) {
      if (mounted) {
        showErrorMessageSnackBar(context, 'Không thể tải file mẫu: $error');
      }
    } finally {
      if (mounted) setState(() => _isDownloadingTemplate = false);
    }
  }

  Future<void> _importQuestionsFromDocx() async {
    if (_isImportingDocx) return;

    ({String name, Uint8List bytes})? picked;
    try {
      if (widget.onPickDocxFile != null) {
        picked = await widget.onPickDocxFile!();
      } else {
        final file = await FilePicker.pickFile(
          dialogTitle: 'Chọn file Word đề trắc nghiệm (.docx)',
          type: FileType.custom,
          allowedExtensions: const ['docx'],
        );
        if (file != null) {
          final bytes = await file.readAsBytes();
          picked = (name: file.name, bytes: bytes);
        }
      }
    } catch (error) {
      if (mounted) {
        showErrorMessageSnackBar(context, 'Không thể mở file Word: $error');
      }
      return;
    }

    if (picked == null || !mounted) return;

    final List<ExamQuestion> questions;
    try {
      questions = parseQuestionsFromDocx(picked.bytes);
    } on FormatException catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error.message);
      return;
    } catch (error) {
      if (mounted) {
        showErrorMessageSnackBar(context, 'Lỗi đọc file đề thi: $error');
      }
      return;
    }

    if (questions.isEmpty) {
      if (mounted) {
        showErrorMessageSnackBar(
          context,
          'Không tìm thấy câu hỏi hợp lệ trong "${picked.name}". Vui lòng kiểm tra định dạng theo cauhoi_mau.docx.',
        );
      }
      return;
    }

    setState(() => _isImportingDocx = true);
    try {
      final durationMins = int.tryParse(_durationCtrl.text.trim());
      final nextConfig = AssignmentExamConfig(
        note: _examConfig.note,
        openAt: _openAtDraft,
        closeAt: _closeAtDraft,
        durationMinutes: durationMins ?? _examConfig.durationMinutes,
        sourceFileName: picked.name,
        questions: questions,
      );
      final updated = await _assignmentsService.update(
        _assignment.id,
        description: nextConfig.encodeDescription(),
        questionsJson: questions.map((q) => q.toMap()).toList(),
        dueDate: _closeAtDraft,
        clearDueDate: _closeAtDraft == null,
      );
      if (!mounted) return;
      setState(() {
        _assignment = updated;
        _examConfig = nextConfig;
        _isImportingDocx = false;
      });
      showInfoSnackBar(
        context,
        'Đã nhập ${questions.length} câu hỏi từ "${picked.name}".',
      );
    } catch (error) {
      if (mounted) {
        setState(() => _isImportingDocx = false);
        showErrorMessageSnackBar(context, error);
      }
    }
  }

  Future<void> _gradeSubmission(
    SubmissionModel sub, {
    double? suggestedScore,
  }) async {
    final result = await showDialog<({double score, String feedback})>(
      context: context,
      builder: (_) => GradeSubmissionDialog(
        submission: sub,
        maxScore: _assignment.maxScore,
        suggestedScore: suggestedScore,
      ),
    );

    if (result == null) return;
    try {
      await _submissionsService.gradeSubmission(
        sub.id,
        score: result.score,
        feedback: result.feedback,
      );
      if (mounted) showInfoSnackBar(context, 'Đã lưu điểm bài làm.');
      await _loadSubmissions();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _openInterviewReview(SubmissionModel sub) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => LecturerInterviewReviewScreen(
          assignment: _assignment,
          submission: sub,
          submissionsService: _submissionsService,
          interviewAnswersService: widget.interviewAnswersService,
        ),
      ),
    );
    if (changed == true && mounted) {
      await _loadSubmissions();
    }
  }

  Future<void> _openSubmissionDetail(SubmissionModel sub) async {
    final quizData = StudentQuizSubmissionData.resolveFromSubmission(sub);
    final eval = quizData?.evaluate(
      _examConfig.questions,
      maxScore: _assignment.maxScore,
    );

    final shouldGrade = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => StudentSubmissionDetailSheet(
        assignment: _assignment,
        examConfig: _examConfig,
        submission: sub,
        quizData: quizData,
        evaluation: eval,
      ),
    );

    if (shouldGrade == true && mounted) {
      await _gradeSubmission(sub, suggestedScore: eval?.autoScore);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MethusSubpageAppBar.bgSurface,
      extendBody: true,
      appBar: MethusSubpageAppBar(
        title: _assignment.title,
        scrollProgress: _scrollProgress,
      ),
      bottomNavigationBar: MethusFloatingNavBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) {
          if (_selectedTab == index) return;
          if (_scrollProgress.value != 0) {
            _scrollProgress.value = 0;
          }
          setState(() => _selectedTab = index);
        },
        items: [
          const MethusNavItem(
            icon: Icons.event_note_outlined,
            selectedIcon: Icons.event_note,
            label: 'Kíp thi',
          ),
          MethusNavItem(
            icon: Icons.fact_check_outlined,
            selectedIcon: Icons.fact_check,
            label: 'Bài nộp của học sinh (${_submissions.length})',
          ),
          const MethusNavItem(
            icon: Icons.auto_awesome_outlined,
            selectedIcon: Icons.auto_awesome,
            label: 'Phân tích AI',
          ),
        ],
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: IndexedStack(
          index: _selectedTab,
          children: [
            LecturerExamSessionTab(
              examConfig: _examConfig,
              openAtDraft: _openAtDraft,
              closeAtDraft: _closeAtDraft,
              durationController: _durationCtrl,
              isSavingSchedule: _isSavingSchedule,
              isImportingDocx: _isImportingDocx,
              isDownloadingTemplate: _isDownloadingTemplate,
              onPickOpenAt: _pickOpenAt,
              onClearOpenAt: _openAtDraft == null
                  ? null
                  : () => setState(() => _openAtDraft = null),
              onPickCloseAt: _pickCloseAt,
              onClearCloseAt: _closeAtDraft == null
                  ? null
                  : () => setState(() => _closeAtDraft = null),
              onSelectPresetDuration: (mins) {
                _durationCtrl.text = mins.toString();
              },
              onSaveSchedule: _saveSchedule,
              onImportDocx: _importQuestionsFromDocx,
              onDownloadTemplate: _downloadSampleDocx,
            ),
            LecturerSubmissionsTab(
              assignment: _assignment,
              examConfig: _examConfig,
              submissions: _submissions,
              isLoading: _isLoadingSubmissions,
              onRefresh: _loadSubmissions,
              onOpenDetail: _openSubmissionDetail,
              onOpenInterviewReview: _openInterviewReview,
              onGrade: _gradeSubmission,
            ),
            LecturerAiAnalysisTab(
              assignment: _assignment,
              examConfig: _examConfig,
              submissions: _submissions,
            ),
          ],
        ),
      ),
    );
  }
}
