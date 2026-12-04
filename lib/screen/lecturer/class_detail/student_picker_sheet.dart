import 'dart:async';

import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Bottom sheet tìm kiếm sinh viên theo MSSV / Họ tên / Email và thêm trực tiếp vào lớp.
class StudentPickerSheet extends StatefulWidget {
  const StudentPickerSheet({
    super.key,
    required this.classId,
    required this.lecturerId,
    required this.alreadyActiveStudentIds,
    required this.profilesService,
    required this.classStudentsService,
  });

  final String classId;
  final String lecturerId;
  final Set<String> alreadyActiveStudentIds;
  final ProfilesService profilesService;
  final ClassStudentsService classStudentsService;

  @override
  State<StudentPickerSheet> createState() => _StudentPickerSheetState();
}

class _StudentPickerSheetState extends State<StudentPickerSheet> {
  final _searchCtrl = TextEditingController();
  List<UserProfile> _students = [];
  late Set<String> _enrolledIds;
  bool _isLoading = true;
  bool _didChange = false;
  String? _addingId;

  @override
  void initState() {
    super.initState();
    _enrolledIds = Set<String>.from(widget.alreadyActiveStudentIds);
    unawaited(_search(''));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    setState(() => _isLoading = true);
    try {
      final list = await widget.profilesService.searchStudents(query);
      if (!mounted) return;
      setState(() {
        _students = list;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _enroll(UserProfile student) async {
    setState(() => _addingId = student.id);
    try {
      await widget.classStudentsService.enrollStudent(
        classId: widget.classId,
        studentId: student.id,
        addedBy: widget.lecturerId,
      );
      if (!mounted) return;
      setState(() {
        _enrolledIds.add(student.id);
        _didChange = true;
        _addingId = null;
      });
      showInfoSnackBar(context, 'Đã thêm ${student.fullName} vào lớp.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _addingId = null);
      showErrorMessageSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_didChange);
        }
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SizedBox(
          height: 460,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tìm & chọn sinh viên vào lớp',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(_didChange),
                    child: const Text('Xong'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  labelText: 'Tìm theo MSSV, họ tên hoặc email',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.arrow_forward),
                    onPressed: () => unawaited(_search(_searchCtrl.text)),
                  ),
                ),
                onSubmitted: (v) => unawaited(_search(v)),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _students.isEmpty
                    ? const Center(
                        child: Text('Không tìm thấy tài khoản sinh viên nào.'),
                      )
                    : ListView.separated(
                        itemCount: _students.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final student = _students[index];
                          final isAdded = _enrolledIds.contains(student.id);
                          final isBusy = _addingId == student.id;
                          return ListTile(
                            title: Text(student.fullName),
                            subtitle: Text(
                              'MSSV: ${student.studentCodeText} • ${student.email}',
                            ),
                            trailing: isAdded
                                ? const Chip(label: Text('Đã trong lớp'))
                                : FilledButton.tonal(
                                    onPressed: isBusy
                                        ? null
                                        : () => _enroll(student),
                                    child: isBusy
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text('Thêm'),
                                  ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
