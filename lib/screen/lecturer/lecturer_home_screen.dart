import 'dart:async';

import 'package:demo_app/screen/lecturer/lecturer_class_detail_screen.dart';
import 'package:demo_app/screen/lecturer/lecturer_exam_bank_screen.dart';
import 'package:demo_app/screen/lecturer/lecturer_qa_moderation_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/courses_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Không gian Giảng viên (`/gv/*`) theo sơ đồ F01:
/// - Tab 0 (`/gv`): Dashboard 4 KPI lớp · Trọng tâm ôn · Quản lý Môn học (`courses`).
/// - Tab 1 (`/gv/lop`): Năng lực lớp & Danh sách lớp (`classes`, bấm vào thêm SV bằng MSSV).
/// - Tab 2 (`/gv/de` · `/gv/giao-de`): Kho đề & Giao bài.
/// - Tab 3 (`/gv/duyet`): Duyệt hỏi đáp.
class LecturerHomeScreen extends StatefulWidget {
  const LecturerHomeScreen({
    super.key,
    required this.profile,
    required this.onSignOut,
    this.onProfileUpdated,
    this.warning,
    this.classesService,
    this.coursesService,
    this.classStudentsService,
    this.assignmentsService,
    this.submissionsService,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;
  final Future<void> Function()? onProfileUpdated;
  final String? warning;
  final ClassesService? classesService;
  final CoursesService? coursesService;
  final ClassStudentsService? classStudentsService;
  final AssignmentsService? assignmentsService;
  final SubmissionsService? submissionsService;

  @override
  State<LecturerHomeScreen> createState() => _LecturerHomeScreenState();
}

class _LecturerHomeScreenState extends State<LecturerHomeScreen> {
  late final ClassesService _classesService;
  late final CoursesService _coursesService;
  late final ClassStudentsService _classStudentsService;
  late final AssignmentsService _assignmentsService;
  late final SubmissionsService _submissionsService;

  int _navIndex = 0;
  List<ClassModel> _classes = [];
  List<CourseModel> _courses = [];
  int _totalActiveStudents = 0;
  int _totalAssignments = 0;
  int _ungradedSubmissions = 0;
  Map<String, int> _studentCountByClass = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _classesService = widget.classesService ?? ClassesService();
    _coursesService = widget.coursesService ?? CoursesService();
    _classStudentsService =
        widget.classStudentsService ?? ClassStudentsService();
    _assignmentsService = widget.assignmentsService ?? AssignmentsService();
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    unawaited(_loadData());
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _classesService.getByLecturer(widget.profile.id),
        _coursesService.getAll(),
      ]);
      final classes = results[0] as List<ClassModel>;
      final courses = results[1] as List<CourseModel>;
      final classIds = classes.map((c) => c.id).toList();

      final studentCounts = <String, int>{};
      int totalStudents = 0;
      int totalAssignments = 0;
      int ungraded = 0;

      if (classIds.isNotEmpty) {
        try {
          final kpiResults = await Future.wait([
            _classStudentsService.getStudentsByClasses(classIds),
            _assignmentsService.getByClasses(classIds),
          ]);
          final enrollments = kpiResults[0] as List<ClassStudentModel>;
          final assignments = kpiResults[1] as List<AssignmentModel>;
          totalStudents = enrollments.length;
          totalAssignments = assignments.length;
          for (final item in enrollments) {
            studentCounts[item.classId] =
                (studentCounts[item.classId] ?? 0) + 1;
          }
          if (assignments.isNotEmpty) {
            final subs = await _submissionsService.getByAssignments(
              assignments.map((a) => a.id).toList(),
            );
            ungraded = subs.where((s) => !s.isGraded).length;
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _classes = classes;
        _courses = courses;
        _studentCountByClass = studentCounts;
        _totalActiveStudents = totalStudents;
        _totalAssignments = totalAssignments;
        _ungradedSubmissions = ungraded;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showErrorMessageSnackBar(context, 'Lỗi tải dữ liệu: $error');
    }
  }

  Future<void> _openClassDialog({ClassModel? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final semesterCtrl = TextEditingController(
      text: existing?.semester ?? '2026-1',
    );
    final roomCtrl = TextEditingController(text: existing?.room ?? '');
    final validCourseIds = _courses.map((c) => c.id).toSet();
    String? selectedCourseId =
        existing?.courseId != null && validCourseIds.contains(existing!.courseId)
        ? existing.courseId
        : null;
    String selectedStatus = existing?.status ?? 'active';
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Tạo lớp học mới' : 'Cập nhật lớp học'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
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
                        'Mã lớp (class_code) sẽ tự động tăng khi tạo.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tên lớp học (VD: GT01 - Giải tích 1)',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Vui lòng nhập tên lớp'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedCourseId,
                    decoration: const InputDecoration(
                      labelText: 'Môn học (tuỳ chọn)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Chưa gắn môn học'),
                      ),
                      ..._courses.map(
                        (c) => DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text('${c.codeLabel} - ${c.name}'),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setDialogState(() => selectedCourseId = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: semesterCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Học kỳ (VD: 2026-1)',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Vui lòng nhập học kỳ'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: roomCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Phòng học (tuỳ chọn)',
                    ),
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedStatus,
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
                          setDialogState(() => selectedStatus = value);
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
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Huỷ'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(dialogCtx).pop(true);
                }
              },
              child: Text(existing == null ? 'Tạo lớp' : 'Lưu'),
            ),
          ],
        ),
      ),
    );

    final nameText = nameCtrl.text;
    final semesterText = semesterCtrl.text;
    final roomText = roomCtrl.text;
    nameCtrl.dispose();
    semesterCtrl.dispose();
    roomCtrl.dispose();

    if (saved != true) return;
    try {
      if (existing == null) {
        await _classesService.create(
          courseId: selectedCourseId,
          lecturerId: widget.profile.id,
          name: nameText,
          semester: semesterText,
          room: roomText,
        );
        if (mounted) showInfoSnackBar(context, 'Đã tạo lớp học mới.');
      } else {
        await _classesService.update(
          existing.id,
          courseId: selectedCourseId,
          clearCourse: selectedCourseId == null,
          name: nameText,
          semester: semesterText,
          room: roomText,
          status: selectedStatus,
        );
        if (mounted) showInfoSnackBar(context, 'Đã cập nhật lớp học.');
      }
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _deleteClass(ClassModel cls) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Xoá lớp học?'),
        content: Text(
          'Bạn có chắc muốn xoá lớp "${cls.name}" (${cls.codeLabel})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _classesService.delete(cls.id);
      if (mounted) showInfoSnackBar(context, 'Đã xoá lớp học.');
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _openCourseDialog({CourseModel? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final creditsCtrl = TextEditingController(
      text: (existing?.credits ?? 3).toString(),
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(existing == null ? 'Thêm môn học' : 'Sửa môn học'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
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
                      'Mã môn (course_code) sẽ tự động tăng khi tạo.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên môn học (VD: Giải tích 1)',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Vui lòng nhập tên môn'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: creditsCtrl,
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
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Mô tả (tuỳ chọn)',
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
              if (formKey.currentState!.validate()) {
                Navigator.of(dialogCtx).pop(true);
              }
            },
            child: Text(existing == null ? 'Thêm' : 'Lưu'),
          ),
        ],
      ),
    );

    final nameText = nameCtrl.text;
    final creditsText = creditsCtrl.text;
    final descText = descCtrl.text;
    nameCtrl.dispose();
    creditsCtrl.dispose();
    descCtrl.dispose();

    if (saved != true) return;
    try {
      final credits = int.parse(creditsText.trim());
      if (existing == null) {
        await _coursesService.create(
          name: nameText,
          credits: credits,
          description: descText,
        );
        if (mounted) showInfoSnackBar(context, 'Đã thêm môn học.');
      } else {
        await _coursesService.update(
          existing.id,
          name: nameText,
          credits: credits,
          description: descText,
        );
        if (mounted) showInfoSnackBar(context, 'Đã cập nhật môn học.');
      }
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _deleteCourse(CourseModel course) async {
    try {
      await _coursesService.delete(course.id);
      if (mounted) showInfoSnackBar(context, 'Đã xoá môn học.');
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  void _openClassDetail(ClassModel cls) {
    unawaited(
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => LecturerClassDetailScreen(
                classModel: cls,
                lecturerProfile: widget.profile,
                classStudentsService: _classStudentsService,
                assignmentsService: _assignmentsService,
                submissionsService: _submissionsService,
              ),
            ),
          )
          .then((_) {
            if (mounted) unawaited(_loadData());
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Giảng viên'),
            Text(
              '${widget.profile.fullName} • ${widget.profile.email}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _isLoading ? null : _loadData,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Đổi mật khẩu',
            onPressed: () {
              unawaited(Navigator.of(context).pushNamed('/update-password'));
            },
            icon: const Icon(Icons.lock_reset),
          ),
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (idx) => setState(() => _navIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.class_outlined),
            selectedIcon: Icon(Icons.class_),
            label: 'Lớp học',
          ),
          NavigationDestination(
            icon: Icon(Icons.library_books_outlined),
            selectedIcon: Icon(Icons.library_books),
            label: 'Kho đề',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum),
            label: 'Hỏi đáp',
          ),
        ],
      ),
      floatingActionButton: switch (_navIndex) {
        0 => FloatingActionButton.extended(
          onPressed: () => _openCourseDialog(),
          icon: const Icon(Icons.add),
          label: const Text('Thêm môn'),
        ),
        1 => FloatingActionButton.extended(
          onPressed: () => _openClassDialog(),
          icon: const Icon(Icons.add),
          label: const Text('Tạo lớp'),
        ),
        _ => null,
      },
      body: Column(
        children: [
          if (widget.warning != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Material(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    widget.warning!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : switch (_navIndex) {
                    0 => _buildDashboardTab(theme),
                    1 => _buildClassesTab(theme),
                    2 => LecturerExamBankView(
                      classes: _classes,
                      assignmentsService: _assignmentsService,
                      onAssignmentCreated: _loadData,
                    ),
                    _ => const LecturerQaModerationView(),
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTab(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          Text(
            'Tổng quan Giảng viên (/gv)',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          // 4 KPI lớp theo sơ đồ F01
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth >= 600 ? 4 : 2;
              return GridView.count(
                crossAxisCount: crossAxisCount,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: crossAxisCount == 4 ? 1.9 : 2.1,
                children: [
                  _KpiCard(
                    icon: Icons.class_outlined,
                    label: 'Lớp phụ trách',
                    value: '${_classes.length}',
                    color: colorScheme.primary,
                  ),
                  _KpiCard(
                    icon: Icons.people_outline,
                    label: 'Tổng sinh viên',
                    value: '$_totalActiveStudents',
                    color: const Color(0xFF16A34A),
                  ),
                  _KpiCard(
                    icon: Icons.assignment_outlined,
                    label: 'Bài tập đã giao',
                    value: '$_totalAssignments',
                    color: const Color(0xFF7C3AED),
                  ),
                  _KpiCard(
                    icon: Icons.grading_outlined,
                    label: 'Bài chờ chấm',
                    value: '$_ungradedSubmissions',
                    color: const Color(0xFFD97706),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Lớp học gần đây',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _openClassDialog(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Tạo lớp'),
              ),
            ],
          ),
          if (_classes.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có lớp học nào. Nhấn "Tạo lớp" để bắt đầu.'),
              ),
            )
          else
            ..._classes.take(3).map((cls) => _buildClassCard(cls)),
          const SizedBox(height: 16),
          Text(
            'Quản lý Môn học (${_courses.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (_courses.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có môn học nào. Nhấn "Thêm môn" để tạo mới.'),
              ),
            )
          else
            ..._courses.map(
              (course) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(course.courseCode?.toString() ?? 'M'),
                    ),
                    title: Text(
                      '${course.codeLabel} - ${course.name}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${course.credits} tín chỉ${course.description != null ? ' • ${course.description}' : ''}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') {
                          unawaited(_openCourseDialog(existing: course));
                        } else if (value == 'delete') {
                          unawaited(_deleteCourse(course));
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Sửa môn học'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Xoá môn học'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildClassesTab(ThemeData theme) {
    if (_classes.isEmpty) {
      return Center(
        child: Text(
          'Chưa có lớp học nào.\nNhấn "Tạo lớp" để bắt đầu và thêm sinh viên bằng MSSV.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          Text(
            'Năng lực lớp & Quản lý sinh viên (/gv/lop)',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Chạm vào lớp học để thêm sinh viên bằng MSSV, giao bài tập và chấm điểm.',
          ),
          const SizedBox(height: 12),
          ..._classes.map(_buildClassCard),
        ],
      ),
    );
  }

  Widget _buildClassCard(ClassModel cls) {
    final studentCount = _studentCountByClass[cls.id] ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: CircleAvatar(
            child: Text(
              cls.classCode?.toString() ??
                  (cls.name.isNotEmpty ? cls.name[0].toUpperCase() : 'L'),
            ),
          ),
          title: Text(
            cls.name,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              [
                cls.codeLabel,
                'HK: ${cls.semester}',
                '$studentCount SV',
                if (cls.room != null && cls.room!.isNotEmpty)
                  'Phòng: ${cls.room}',
                if (cls.course != null) 'Môn: ${cls.course!.name}',
              ].join(' • '),
            ),
          ),
          trailing: PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'detail') {
                _openClassDetail(cls);
              } else if (value == 'edit') {
                unawaited(_openClassDialog(existing: cls));
              } else if (value == 'delete') {
                unawaited(_deleteClass(cls));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'detail',
                child: Text('Mở lớp & Thêm sinh viên'),
              ),
              PopupMenuItem(value: 'edit', child: Text('Sửa lớp học')),
              PopupMenuItem(value: 'delete', child: Text('Xoá lớp học')),
            ],
          ),
          onTap: () => _openClassDetail(cls),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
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
      child: Padding(
        padding: const EdgeInsets.all(12),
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
