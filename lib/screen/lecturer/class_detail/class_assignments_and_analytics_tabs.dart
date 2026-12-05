import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Tab "Bài tập" của lớp học phía Giảng viên.
class ClassAssignmentsTab extends StatelessWidget {
  const ClassAssignmentsTab({
    super.key,
    required this.assignments,
    required this.allSubmissions,
    required this.activeStudentCount,
    required this.onRefresh,
    required this.onOpenDetail,
    required this.onEdit,
    required this.onDelete,
  });

  final List<AssignmentModel> assignments;
  final List<SubmissionModel> allSubmissions;
  final int activeStudentCount;
  final Future<void> Function() onRefresh;
  final ValueChanged<AssignmentModel> onOpenDetail;
  final ValueChanged<AssignmentModel> onEdit;
  final ValueChanged<AssignmentModel> onDelete;

  Widget _buildInfoLine(String label, String value) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: value),
        ],
      ),
      style: const TextStyle(fontSize: 13, height: 1.4),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (assignments.isEmpty) {
      return const Center(
        child: Text('Chưa có bài tập nào. Nhấn "Tạo bài tập" để thêm mới.'),
      );
    }

    final sortedAssignments = List<AssignmentModel>.from(assignments)
      ..sort((a, b) {
        final aTime = a.createdAt;
        final bTime = b.createdAt;
        if (aTime != null && bTime != null) {
          return aTime.compareTo(bTime);
        }
        if (aTime != null) return -1;
        if (bTime != null) return 1;
        return (a.assignmentCode ?? 0).compareTo(b.assignmentCode ?? 0);
      });

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
        itemCount: sortedAssignments.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final assignment = sortedAssignments[index];
          final subCount = allSubmissions
              .where((s) => s.assignmentId == assignment.id)
              .length;
          final examCfg = AssignmentExamConfig.fromAssignment(assignment);
          final scheduleText =
              (examCfg.openAt != null || examCfg.closeAt != null)
              ? '${examCfg.openAt != null ? formatDateTimeVi(examCfg.openAt) : '...'} - ${examCfg.closeAt != null ? formatDateTimeVi(examCfg.closeAt) : '...'}'
              : (assignment.dueDate != null
                    ? formatDateTimeVi(assignment.dueDate)
                    : 'Chưa đặt lịch');
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              leading: CircleAvatar(child: Text('${index + 1}')),
              title: Text(
                assignment.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoLine('Điểm tối đa:', '${assignment.maxScore}'),
                    _buildInfoLine(
                      'Số câu hỏi:',
                      '${examCfg.questions.length}',
                    ),
                    _buildInfoLine(
                      'Bài nộp:',
                      '$subCount/$activeStudentCount',
                    ),
                    _buildInfoLine('Kíp thi:', scheduleText),
                  ],
                ),
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'grade') {
                    onOpenDetail(assignment);
                  } else if (value == 'edit') {
                    onEdit(assignment);
                  } else if (value == 'delete') {
                    onDelete(assignment);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'grade',
                    child: Text('Kíp thi & Bài nộp'),
                  ),
                  PopupMenuItem(value: 'edit', child: Text('Sửa bài tập')),
                  PopupMenuItem(value: 'delete', child: Text('Xoá bài tập')),
                ],
              ),
              onTap: () => onOpenDetail(assignment),
            ),
          );
        },
      ),
    );
  }
}

/// Tab "Năng lực lớp" của lớp học phía Giảng viên.
class ClassAnalyticsTab extends StatelessWidget {
  const ClassAnalyticsTab({
    super.key,
    required this.classModel,
    required this.activeStudentCount,
    required this.assignments,
    required this.allSubmissions,
  });

  final ClassModel classModel;
  final int activeStudentCount;
  final List<AssignmentModel> assignments;
  final List<SubmissionModel> allSubmissions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final assignmentMap = {for (final a in assignments) a.id: a};
    final effectiveScores = <double>[];
    for (final sub in allSubmissions) {
      final a = assignmentMap[sub.assignmentId];
      if (a != null) {
        final cfg = AssignmentExamConfig.fromAssignment(a);
        final resolved = resolveSubmissionScore(
          sub,
          cfg,
          maxScore: a.maxScore,
        );
        if (resolved != null) effectiveScores.add(resolved);
      } else if (sub.score != null) {
        effectiveScores.add(sub.score!);
      }
    }
    final avgScore = effectiveScores.isEmpty
        ? null
        : effectiveScores.reduce((a, b) => a + b) / effectiveScores.length;
    final expectedSubs = activeStudentCount * assignments.length;
    final completionRate = expectedSubs == 0
        ? 0.0
        : (allSubmissions.length / expectedSubs).clamp(0.0, 1.0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phân tích năng lực lớp ${classModel.name}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        label: 'Sĩ số hiện tại',
                        value: '$activeStudentCount',
                      ),
                    ),
                    Expanded(
                      child: _StatTile(
                        label: 'Tỉ lệ nộp bài',
                        value: '${(completionRate * 100).round()}%',
                      ),
                    ),
                    Expanded(
                      child: _StatTile(
                        label: 'Điểm TB',
                        value: avgScore == null
                            ? '--'
                            : avgScore.toStringAsFixed(1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          color: const Color(0xFFEDF6ED),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_outlined,
                      color: Color(0xFF1B3B2E),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Phân tích lớp học bằng AI',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1B3B2E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Khu vực dành cho đội ngũ kỹ sư AI tích hợp tính năng phân tích năng lực lớp học và gợi ý kiến thức trọng tâm.',
                  style: TextStyle(color: Color(0xFF374151), height: 1.4),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// Hộp thoại tạo / sửa thông tin cơ bản của Bài tập / Kíp thi.
class AssignmentFormDialog extends StatefulWidget {
  const AssignmentFormDialog({super.key, this.existing});

  final AssignmentModel? existing;

  @override
  State<AssignmentFormDialog> createState() => _AssignmentFormDialogState();
}

class _AssignmentFormDialogState extends State<AssignmentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _maxScoreCtrl;
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final existingConfig = existing == null
        ? null
        : AssignmentExamConfig.fromAssignment(existing);
    _titleCtrl = TextEditingController(text: existing?.title ?? '');
    _descCtrl = TextEditingController(text: existingConfig?.note ?? '');
    _maxScoreCtrl = TextEditingController(
      text: (existing?.maxScore ?? 10).toString(),
    );
    _dueDate = existing?.dueDate;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _maxScoreCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(existing == null ? 'Tạo bài tập' : 'Cập nhật bài tập'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Tiêu đề'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Vui lòng nhập tiêu đề'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Mô tả / Yêu cầu',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _maxScoreCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Điểm tối đa'),
                validator: (v) {
                  final n = double.tryParse(v ?? '');
                  if (n == null || n <= 0) return 'Điểm tối đa phải > 0';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hạn nộp'),
                subtitle: Text(
                  _dueDate == null
                      ? 'Không giới hạn'
                      : formatDateTimeVi(_dueDate),
                ),
                trailing: TextButton(
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate:
                          _dueDate ?? now.add(const Duration(days: 7)),
                      firstDate: now.subtract(const Duration(days: 365)),
                      lastDate: now.add(const Duration(days: 365 * 2)),
                    );
                    if (picked != null && mounted) {
                      setState(() {
                        _dueDate = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          23,
                          59,
                        );
                      });
                    }
                  },
                  child: const Text('Chọn ngày'),
                ),
              ),
            ],
          ),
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
                title: _titleCtrl.text,
                description: _descCtrl.text,
                maxScore: double.parse(_maxScoreCtrl.text.trim()),
                dueDate: _dueDate,
              ));
            }
          },
          child: Text(existing == null ? 'Tạo' : 'Lưu'),
        ),
      ],
    );
  }
}
