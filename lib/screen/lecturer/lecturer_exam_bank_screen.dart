import 'dart:async';

import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình Kho đề & Giao bài cho Giảng viên (`/gv/de` · `/gv/giao-de`):
/// - Duyệt mở / đóng các đề ôn Giải tích & Đại số cho sinh viên.
/// - Tạo đề ôn mới và giao trực tiếp bài tập (`assignments`) vào lớp học.
class LecturerExamBankView extends StatelessWidget {
  const LecturerExamBankView({
    super.key,
    required this.classes,
    required this.assignmentsService,
    required this.onAssignmentCreated,
  });

  final List<ClassModel> classes;
  final AssignmentsService assignmentsService;
  final Future<void> Function() onAssignmentCreated;

  Future<void> _openCreateExamDialog(BuildContext context) async {
    final result =
        await showDialog<({String subject, String topic, String title})>(
          context: context,
          builder: (_) => const _CreateExamDialog(),
        );

    if (result == null) return;
    LearningHubStore.instance.addCustomExam(
      subject: result.subject,
      topic: result.topic,
      title: result.title,
    );
    if (context.mounted) {
      showInfoSnackBar(context, 'Đã thêm đề "${result.title}" vào kho đề mở.');
    }
  }

  Future<void> _assignExamToClass(
    BuildContext context,
    ExamBankItem exam,
  ) async {
    if (classes.isEmpty) {
      showErrorMessageSnackBar(
        context,
        'Bạn chưa có lớp học nào. Hãy tạo lớp trước khi giao đề.',
      );
      return;
    }

    String selectedClassId = classes.first.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Giao đề làm bài tập cho lớp'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                exam.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedClassId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Chọn lớp nhận bài'),
                items: classes
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c.id,
                        child: Text(
                          '${c.codeLabel} - ${c.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedClassId = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Huỷ'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Giao bài'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    try {
      await assignmentsService.create(
        classId: selectedClassId,
        title: exam.title,
        description:
            'Đề ôn ${exam.subject} (${exam.topic}) • ${exam.durationMinutes} phút • ${exam.questionCount} câu.',
        dueDate: DateTime.now().add(const Duration(days: 7)),
      );
      if (context.mounted) {
        showInfoSnackBar(context, 'Đã giao đề "${exam.title}" cho lớp.');
      }
      await onAssignmentCreated();
    } catch (error) {
      if (context.mounted) showErrorMessageSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = LearningHubStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Kho đề & Giao bài (/gv/de · /gv/giao-de)',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => unawaited(_openCreateExamDialog(context)),
                  icon: const Icon(Icons.add),
                  label: const Text('Tạo đề ôn'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Bật/tắt trạng thái duyệt mở đề cho sinh viên hoặc bấm "Giao cho lớp" để tạo bài tập trên bảng assignments.',
            ),
            const SizedBox(height: 12),
            ...store.examBank.map(
              (exam) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                exam.title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Switch(
                              value: exam.isApprovedByLecturer,
                              onChanged: (_) =>
                                  store.toggleExamApproval(exam.id),
                            ),
                          ],
                        ),
                        Text(
                          '${exam.subject} • ${exam.topic} • ${exam.durationMinutes} phút • ${exam.isApprovedByLecturer ? 'Đang mở cho SV' : 'Đang ẩn'}',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.tonalIcon(
                            onPressed: () =>
                                unawaited(_assignExamToClass(context, exam)),
                            icon: const Icon(Icons.send_outlined, size: 18),
                            label: const Text('Giao cho lớp'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CreateExamDialog extends StatefulWidget {
  const _CreateExamDialog();

  @override
  State<_CreateExamDialog> createState() => _CreateExamDialogState();
}

class _CreateExamDialogState extends State<_CreateExamDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _topicCtrl = TextEditingController(text: 'Giới hạn');
  String _subject = 'Giải tích 1';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _topicCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tạo đề ôn mới cho kho đề'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _subject,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Môn học'),
              items: const [
                DropdownMenuItem(
                  value: 'Giải tích 1',
                  child: Text('Giải tích 1'),
                ),
                DropdownMenuItem(
                  value: 'Giải tích 2',
                  child: Text('Giải tích 2'),
                ),
                DropdownMenuItem(
                  value: 'Đại số tuyến tính',
                  child: Text('Đại số tuyến tính'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _subject = v);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _topicCtrl,
              decoration: const InputDecoration(labelText: 'Chuyên đề'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Nhập chuyên đề' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Tên đề ôn'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Nhập tên đề ôn' : null,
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
                subject: _subject,
                topic: _topicCtrl.text,
                title: _titleCtrl.text,
              ));
            }
          },
          child: const Text('Tạo đề'),
        ),
      ],
    );
  }
}
