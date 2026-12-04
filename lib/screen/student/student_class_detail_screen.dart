import 'dart:async';

import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình chi tiết lớp học của Sinh viên (`/sv/lop`):
/// - Xem danh sách bài tập (`assignments`, có mã bài tập tự tăng)
/// - Nộp bài / Cập nhật bài (`submissions`) và xem điểm, nhận xét từ giảng viên.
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

  Future<void> _openSubmitDialog(AssignmentModel assignment) async {
    final existing = _submissionsByAssignment[assignment.id];
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final fileUrlCtrl = TextEditingController(text: existing?.fileUrl ?? '');
    final formKey = GlobalKey<FormState>();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Nộp bài: ${assignment.title}'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: contentCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Nội dung bài làm / Công thức',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: fileUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Link ảnh / tệp đính kèm (tuỳ chọn)',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () {
              if (contentCtrl.text.trim().isEmpty &&
                  fileUrlCtrl.text.trim().isEmpty) {
                showErrorMessageSnackBar(
                  dialogCtx,
                  'Vui lòng nhập nội dung hoặc link tệp.',
                );
                return;
              }
              Navigator.of(dialogCtx).pop(true);
            },
            child: Text(existing == null ? 'Nộp bài' : 'Cập nhật'),
          ),
        ],
      ),
    );

    final contentText = contentCtrl.text;
    final fileUrlText = fileUrlCtrl.text;
    contentCtrl.dispose();
    fileUrlCtrl.dispose();

    if (submitted != true) return;
    try {
      await _submissionsService.upsertSubmission(
        assignmentId: assignment.id,
        studentId: widget.studentProfile.id,
        content: contentText,
        fileUrl: fileUrlText,
      );
      if (mounted) showInfoSnackBar(context, 'Đã nộp bài thành công.');
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cls = widget.classModel;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cls.name),
            Text(
              '${cls.codeLabel} • HK ${cls.semester}${cls.course != null ? ' • ${cls.course!.name}' : ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _isLoading ? null : _loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _assignments.isEmpty
          ? const Center(child: Text('Lớp học chưa có bài tập nào.'))
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _assignments.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final assignment = _assignments[index];
                  final sub = _submissionsByAssignment[assignment.id];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Chip(
                                label: Text(assignment.codeLabel),
                                visualDensity: VisualDensity.compact,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  assignment.title,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          if (assignment.description != null &&
                              assignment.description!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(assignment.description!),
                          ],
                          const SizedBox(height: 8),
                          Text(
                            'Điểm tối đa: ${assignment.maxScore} • Hạn nộp: ${formatDateTimeVi(assignment.dueDate)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  sub == null
                                      ? 'Trạng thái: Chưa nộp'
                                      : sub.score != null
                                      ? 'Điểm: ${sub.score}/${assignment.maxScore}${sub.feedback != null ? ' • ${sub.feedback}' : ''}'
                                      : 'Đã nộp lúc ${formatDateTimeVi(sub.submittedAt)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              FilledButton.tonal(
                                onPressed: () => _openSubmitDialog(assignment),
                                child: Text(sub == null ? 'Nộp bài' : 'Sửa bài'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
