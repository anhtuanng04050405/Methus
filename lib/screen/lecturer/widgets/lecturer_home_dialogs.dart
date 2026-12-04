import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/courses_service.dart';
import 'package:flutter/material.dart';

/// Thẻ chỉ số tổng quan trên Dashboard Giảng viên.
class LecturerKpiCard extends StatelessWidget {
  const LecturerKpiCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.14),
              foregroundColor: color,
              child: Icon(icon),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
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

/// Hộp thoại tạo / cập nhật lớp học.
class ClassFormDialog extends StatefulWidget {
  const ClassFormDialog({super.key, required this.courses, this.existing});

  final ClassModel? existing;
  final List<CourseModel> courses;

  @override
  State<ClassFormDialog> createState() => _ClassFormDialogState();
}

class _ClassFormDialogState extends State<ClassFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _semesterCtrl;
  late final TextEditingController _roomCtrl;
  late String? _selectedCourseId;
  late String _selectedStatus;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _semesterCtrl = TextEditingController(text: existing?.semester ?? '');
    _roomCtrl = TextEditingController(text: existing?.room ?? '');
    final validCourseIds = widget.courses.map((c) => c.id).toSet();
    _selectedCourseId =
        existing?.courseId != null && validCourseIds.contains(existing!.courseId)
        ? existing.courseId
        : null;
    _selectedStatus = existing?.status ?? 'active';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _semesterCtrl.dispose();
    _roomCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(existing == null ? 'Tạo lớp học mới' : 'Cập nhật lớp học'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (existing != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    label: Text('Mã lớp tự động: ${existing.codeLabel}'),
                  ),
                ),
                const SizedBox(height: 10),
              ] else ...[
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Mã lớp học sẽ được hệ thống tạo.',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Tên lớp học'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Vui lòng nhập tên lớp'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _selectedCourseId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Môn học'),
                hint: const Text('Chọn học phần'),
                items: widget.courses
                    .map(
                      (c) => DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(
                          '${c.codeLabel} - ${c.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                validator: (v) =>
                    v == null || v.isEmpty ? 'Vui lòng chọn học phần' : null,
                onChanged: (value) {
                  setState(() => _selectedCourseId = value);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _semesterCtrl,
                decoration: const InputDecoration(labelText: 'Học kỳ'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Vui lòng nhập học kỳ'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _roomCtrl,
                decoration: const InputDecoration(labelText: 'Phòng học'),
              ),
              if (existing != null) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedStatus,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Trạng thái'),
                  items: const [
                    DropdownMenuItem(
                      value: 'active',
                      child: Text('Đang hoạt động'),
                    ),
                    DropdownMenuItem(
                      value: 'completed',
                      child: Text('Đã kết thúc'),
                    ),
                    DropdownMenuItem(
                      value: 'archived',
                      child: Text('Lưu trữ'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedStatus = value);
                    }
                  },
                ),
              ],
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
                name: _nameCtrl.text,
                semester: _semesterCtrl.text,
                room: _roomCtrl.text,
                courseId: _selectedCourseId,
                status: _selectedStatus,
              ));
            }
          },
          child: Text(existing == null ? 'Tạo lớp' : 'Lưu'),
        ),
      ],
    );
  }
}

/// Hộp thoại tạo / sửa học phần (môn học).
class CourseFormDialog extends StatefulWidget {
  const CourseFormDialog({super.key, this.existing});

  final CourseModel? existing;

  @override
  State<CourseFormDialog> createState() => _CourseFormDialogState();
}

class _CourseFormDialogState extends State<CourseFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _creditsCtrl;
  late final TextEditingController _descCtrl;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _creditsCtrl = TextEditingController(
      text: existing?.credits.toString() ?? '',
    );
    _descCtrl = TextEditingController(text: existing?.description ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _creditsCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(existing == null ? 'Thêm môn học' : 'Sửa môn học'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (existing != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    label: Text('Mã môn tự động: ${existing.codeLabel}'),
                  ),
                ),
                const SizedBox(height: 10),
              ] else ...[
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Mã môn sẽ được hệ thống tạo.',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Tên môn học'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Vui lòng nhập tên môn'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _creditsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Số tín chỉ'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  if (n == null || n <= 0) return 'Số tín chỉ phải > 0';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 1,
                decoration: const InputDecoration(labelText: 'Mô tả'),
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
                name: _nameCtrl.text,
                credits: int.parse(_creditsCtrl.text.trim()),
                description: _descCtrl.text,
              ));
            }
          },
          child: Text(existing == null ? 'Thêm' : 'Lưu'),
        ),
      ],
    );
  }
}
