import 'dart:async';

import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Màn hình chi tiết lớp học của Giảng viên (`/gv/lop`):
/// - Tab 1: Quản lý sinh viên trong lớp — thêm bằng MSSV (`add_student_to_class_by_code`),
///   tìm & chọn từ danh sách sinh viên (`profiles`), xoá hoặc khôi phục sinh viên.
/// - Tab 2: Quản lý bài tập (`assignments`) & xem/chấm bài nộp (`submissions`).
/// - Tab 3: Phân tích năng lực lớp & gợi ý kiến thức trọng tâm.
class LecturerClassDetailScreen extends StatefulWidget {
  const LecturerClassDetailScreen({
    super.key,
    required this.classModel,
    required this.lecturerProfile,
    this.classStudentsService,
    this.assignmentsService,
    this.submissionsService,
    this.profilesService,
  });

  final ClassModel classModel;
  final UserProfile lecturerProfile;
  final ClassStudentsService? classStudentsService;
  final AssignmentsService? assignmentsService;
  final SubmissionsService? submissionsService;
  final ProfilesService? profilesService;

  @override
  State<LecturerClassDetailScreen> createState() =>
      _LecturerClassDetailScreenState();
}

class _LecturerClassDetailScreenState extends State<LecturerClassDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ClassStudentsService _classStudentsService;
  late final AssignmentsService _assignmentsService;
  late final SubmissionsService _submissionsService;
  late final ProfilesService _profilesService;

  final _studentCodeCtrl = TextEditingController();
  final _addStudentFormKey = GlobalKey<FormState>();
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);

  List<ClassStudentModel> _allEnrollments = [];
  List<AssignmentModel> _assignments = [];
  List<SubmissionModel> _allSubmissions = [];
  bool _isLoading = true;
  bool _isAddingStudent = false;

  List<ClassStudentModel> get _activeStudents =>
      _allEnrollments.where((e) => e.isActive).toList();

  List<ClassStudentModel> get _inactiveStudents =>
      _allEnrollments.where((e) => !e.isActive).toList();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_scrollProgress.value != 0) {
        _scrollProgress.value = 0;
      }
      if (mounted) setState(() {});
    });
    _classStudentsService =
        widget.classStudentsService ?? ClassStudentsService();
    _assignmentsService = widget.assignmentsService ?? AssignmentsService();
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    _profilesService = widget.profilesService ?? ProfilesService();
    unawaited(_loadData());
  }

  @override
  void dispose() {
    _tabController.dispose();
    _studentCodeCtrl.dispose();
    _scrollProgress.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _classStudentsService.getStudentsInClass(
          widget.classModel.id,
          status: null,
        ),
        _assignmentsService.getByClass(widget.classModel.id),
      ]);
      final enrollments = results[0] as List<ClassStudentModel>;
      final assignments = results[1] as List<AssignmentModel>;

      List<SubmissionModel> submissions = [];
      if (assignments.isNotEmpty) {
        try {
          submissions = await _submissionsService.getByAssignments(
            assignments.map((a) => a.id).toList(),
          );
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _allEnrollments = enrollments;
        _assignments = assignments;
        _allSubmissions = submissions;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _addStudentByCode() async {
    if (!_addStudentFormKey.currentState!.validate()) return;
    setState(() => _isAddingStudent = true);
    try {
      final result = await _classStudentsService.addStudentByCode(
        classId: widget.classModel.id,
        studentCode: _studentCodeCtrl.text,
      );
      if (!mounted) return;
      if (result.success) {
        _studentCodeCtrl.clear();
        final name = result.student?.fullName ?? 'sinh viên';
        final code = result.student?.studentCodeText;
        final msg = result.alreadyEnrolled
            ? '$name${code != null ? ' ($code)' : ''} đã có trong lớp học này.'
            : result.reactivated
            ? 'Đã khôi phục $name vào lớp.'
            : 'Đã thêm $name vào lớp.';
        showInfoSnackBar(context, msg);
        await _loadData();
      } else {
        showErrorMessageSnackBar(
          context,
          result.errorMessage ?? 'Không thể thêm sinh viên.',
        );
      }
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isAddingStudent = false);
    }
  }

  Future<void> _openStudentPickerDialog() async {
    final activeIds = _activeStudents.map((e) => e.studentId).toSet();
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _StudentPickerSheet(
        classId: widget.classModel.id,
        lecturerId: widget.lecturerProfile.id,
        alreadyActiveStudentIds: activeIds,
        profilesService: _profilesService,
        classStudentsService: _classStudentsService,
      ),
    );
    if (added == true) {
      await _loadData();
    }
  }

  Future<void> _removeStudent(ClassStudentModel enrollment) async {
    try {
      await _classStudentsService.updateStatus(
        enrollment.id,
        status: 'removed',
      );
      if (mounted) showInfoSnackBar(context, 'Đã xoá sinh viên khỏi lớp.');
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _restoreStudent(ClassStudentModel enrollment) async {
    try {
      await _classStudentsService.updateStatus(
        enrollment.id,
        status: 'active',
      );
      if (mounted) showInfoSnackBar(context, 'Đã khôi phục sinh viên vào lớp.');
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _openAssignmentDialog({AssignmentModel? existing}) async {
    final result = await showDialog<
        ({String title, String description, double maxScore, DateTime? dueDate})>(
      context: context,
      builder: (_) => _AssignmentFormDialog(existing: existing),
    );

    if (result == null) return;
    try {
      if (existing == null) {
        await _assignmentsService.create(
          classId: widget.classModel.id,
          title: result.title,
          description: result.description,
          dueDate: result.dueDate,
          maxScore: result.maxScore,
        );
        if (mounted) showInfoSnackBar(context, 'Đã tạo bài tập mới.');
      } else {
        await _assignmentsService.update(
          existing.id,
          title: result.title,
          description: result.description,
          dueDate: result.dueDate,
          maxScore: result.maxScore,
        );
        if (mounted) showInfoSnackBar(context, 'Đã cập nhật bài tập.');
      }
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _deleteAssignment(AssignmentModel assignment) async {
    try {
      await _assignmentsService.delete(assignment.id);
      if (mounted) showInfoSnackBar(context, 'Đã xoá bài tập.');
      await _loadData();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  void _openSubmissionsSheet(AssignmentModel assignment) {
    unawaited(
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => _LecturerSubmissionsPage(
                assignment: assignment,
                submissionsService: _submissionsService,
              ),
            ),
          )
          .then((_) {
            if (mounted) unawaited(_loadData());
          }),
    );
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final progress = (notification.metrics.pixels / 80).clamp(0.0, 1.0);
    if ((progress - _scrollProgress.value).abs() > 0.01) {
      _scrollProgress.value = progress;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final isAssignmentsTab = _tabController.index == 1;
    final cls = widget.classModel;

    final tabBar = TabBar(
      controller: _tabController,
      indicatorColor: _MethusClassAppBar._forestGreen,
      indicatorWeight: 2.5,
      labelColor: _MethusClassAppBar._forestGreen,
      unselectedLabelColor: _MethusClassAppBar._textMuted,
      dividerColor: _MethusClassAppBar._cardBorder,
      labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      unselectedLabelStyle: const TextStyle(
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
      tabs: [
        Tab(
          icon: const Icon(Icons.people_outline),
          text: 'Sinh viên (${_activeStudents.length})',
        ),
        Tab(
          icon: const Icon(Icons.assignment_outlined),
          text: 'Bài tập (${_assignments.length})',
        ),
        const Tab(
          icon: Icon(Icons.insights_outlined),
          text: 'Năng lực lớp',
        ),
      ],
    );

    return Scaffold(
      backgroundColor: _MethusClassAppBar._bgSurface,
      appBar: _MethusClassAppBar(
        classModel: cls,
        tabBar: tabBar,
        scrollProgress: _scrollProgress,
      ),
      floatingActionButton: isAssignmentsTab
          ? FloatingActionButton.extended(
              onPressed: () => _openAssignmentDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Tạo bài tập'),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildStudentsTab(),
                  _buildAssignmentsTab(),
                  _buildAnalyticsTab(),
                ],
              ),
            ),
    );
  }

  Widget _buildStudentsTab() {
    final theme = Theme.of(context);
    final activeStudents = _activeStudents;
    final inactiveStudents = _inactiveStudents;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _addStudentFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Thêm sinh viên vào lớp bằng MSSV',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _openStudentPickerDialog,
                          icon: const Icon(Icons.search_rounded, size: 18),
                          label: const Text('Tìm SV'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _studentCodeCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Nhập MSSV (VD: 100001)',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (!RegExp(r'^[0-9]+$').hasMatch(trimmed)) {
                                return 'MSSV chỉ gồm chữ số (VD: 100001)';
                              }
                              return null;
                            },
                            onFieldSubmitted: (_) =>
                                unawaited(_addStudentByCode()),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 54,
                          child: FilledButton.icon(
                            onPressed: _isAddingStudent
                                ? null
                                : _addStudentByCode,
                            icon: _isAddingStudent
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.person_add_alt_1),
                            label: const Text('Thêm'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Sinh viên đang học (${activeStudents.length})',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (activeStudents.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Chưa có sinh viên nào trong lớp.\nNhập MSSV hoặc nhấn "Tìm SV" để thêm sinh viên.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            ...activeStudents.map((item) {
              final student = item.student;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(
                        (student?.fullName.isNotEmpty ?? false)
                            ? student!.fullName[0].toUpperCase()
                            : 'S',
                      ),
                    ),
                    title: Text(
                      student?.fullName ?? item.studentId,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'MSSV: ${student?.studentCodeText ?? 'N/A'} • ${student?.email ?? ''}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Xoá khỏi lớp',
                      icon: const Icon(Icons.person_remove_outlined),
                      onPressed: () => _removeStudent(item),
                    ),
                  ),
                ),
              );
            }),
          if (inactiveStudents.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Đã xoá / rút lớp (${inactiveStudents.length})',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            ...inactiveStudents.map((item) {
              final student = item.student;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  color: theme.colorScheme.surfaceContainerLowest,
                  child: ListTile(
                    title: Text(student?.fullName ?? item.studentId),
                    subtitle: Text(
                      'MSSV: ${student?.studentCodeText ?? 'N/A'} • Trạng thái: ${item.status}',
                    ),
                    trailing: TextButton.icon(
                      onPressed: () => _restoreStudent(item),
                      icon: const Icon(Icons.restore),
                      label: const Text('Khôi phục'),
                    ),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildAssignmentsTab() {
    if (_assignments.isEmpty) {
      return const Center(
        child: Text('Chưa có bài tập nào. Nhấn "Tạo bài tập" để thêm mới.'),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        itemCount: _assignments.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final assignment = _assignments[index];
          final subCount = _allSubmissions
              .where((s) => s.assignmentId == assignment.id)
              .length;
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Text(assignment.assignmentCode?.toString() ?? '#'),
              ),
              title: Text(
                '${assignment.codeLabel} • ${assignment.title}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Điểm tối đa: ${assignment.maxScore} • Bài nộp: $subCount • Hạn: ${formatDateTimeVi(assignment.dueDate)}',
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'grade') {
                    _openSubmissionsSheet(assignment);
                  } else if (value == 'edit') {
                    unawaited(_openAssignmentDialog(existing: assignment));
                  } else if (value == 'delete') {
                    unawaited(_deleteAssignment(assignment));
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'grade',
                    child: Text('Xem bài nộp & Chấm điểm'),
                  ),
                  PopupMenuItem(value: 'edit', child: Text('Sửa bài tập')),
                  PopupMenuItem(value: 'delete', child: Text('Xoá bài tập')),
                ],
              ),
              onTap: () => _openSubmissionsSheet(assignment),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAnalyticsTab() {
    final theme = Theme.of(context);
    final graded = _allSubmissions.where((s) => s.score != null).toList();
    final avgScore = graded.isEmpty
        ? null
        : graded.map((s) => s.score!).reduce((a, b) => a + b) / graded.length;
    final expectedSubs = _activeStudents.length * _assignments.length;
    final completionRate = expectedSubs == 0
        ? 0.0
        : (_allSubmissions.length / expectedSubs).clamp(0.0, 1.0);
    final wrongTopics = LearningHubStore.instance.wrongQuestions;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phân tích năng lực lớp ${widget.classModel.name}',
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
                        value: '${_activeStudents.length}',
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
          color: const Color(0xFFEFF6FF),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gợi ý kiến thức trọng tâm cần ôn',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1D4ED8),
                  ),
                ),
                const SizedBox(height: 8),
                if (wrongTopics.isEmpty)
                  const Text(
                    'Chưa ghi nhận câu sai tập trung. Tiếp tục theo dõi bài tập lớp.',
                  )
                else
                  ...wrongTopics.take(4).map(
                    (w) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '• ${w.subject} (${w.topic}): ${w.prompt} — độ hiểu bản chất ${w.understandingPercent}%',
                      ),
                    ),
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

/// Bottom sheet tìm kiếm sinh viên theo MSSV / Họ tên / Email và thêm trực tiếp vào lớp.
class _StudentPickerSheet extends StatefulWidget {
  const _StudentPickerSheet({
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
  State<_StudentPickerSheet> createState() => _StudentPickerSheetState();
}

class _StudentPickerSheetState extends State<_StudentPickerSheet> {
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

class _LecturerSubmissionsPage extends StatefulWidget {
  const _LecturerSubmissionsPage({
    required this.assignment,
    required this.submissionsService,
  });

  final AssignmentModel assignment;
  final SubmissionsService submissionsService;

  @override
  State<_LecturerSubmissionsPage> createState() =>
      _LecturerSubmissionsPageState();
}

class _LecturerSubmissionsPageState extends State<_LecturerSubmissionsPage> {
  List<SubmissionModel> _submissions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final list = await widget.submissionsService.getByAssignment(
        widget.assignment.id,
      );
      if (!mounted) return;
      setState(() {
        _submissions = list;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _grade(SubmissionModel sub) async {
    final result = await showDialog<({double score, String feedback})>(
      context: context,
      builder: (_) => _GradeSubmissionDialog(
        submission: sub,
        maxScore: widget.assignment.maxScore,
      ),
    );

    if (result == null) return;
    try {
      await widget.submissionsService.gradeSubmission(
        sub.id,
        score: result.score,
        feedback: result.feedback,
      );
      if (mounted) showInfoSnackBar(context, 'Đã lưu điểm.');
      await _load();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Bài nộp: ${widget.assignment.title}')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _submissions.isEmpty
          ? const Center(child: Text('Chưa có sinh viên nào nộp bài.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _submissions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final sub = _submissions[index];
                return Card(
                  child: ListTile(
                    title: Text(
                      '${sub.student?.fullName ?? sub.studentId} (${sub.student?.studentCodeText ?? 'N/A'})',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (sub.content != null && sub.content!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('Nội dung: ${sub.content}'),
                          ),
                        if (sub.fileUrl != null && sub.fileUrl!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('Link tệp: ${sub.fileUrl}'),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            sub.score == null
                                ? 'Chưa chấm điểm • Nộp lúc ${formatDateTimeVi(sub.submittedAt)}'
                                : 'Điểm: ${sub.score}/${widget.assignment.maxScore}${sub.feedback != null ? ' • ${sub.feedback}' : ''}',
                          ),
                        ),
                      ],
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () => _grade(sub),
                      child: const Text('Chấm'),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _AssignmentFormDialog extends StatefulWidget {
  const _AssignmentFormDialog({this.existing});

  final AssignmentModel? existing;

  @override
  State<_AssignmentFormDialog> createState() => _AssignmentFormDialogState();
}

class _AssignmentFormDialogState extends State<_AssignmentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _maxScoreCtrl;
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleCtrl = TextEditingController(text: existing?.title ?? '');
    _descCtrl = TextEditingController(text: existing?.description ?? '');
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

class _GradeSubmissionDialog extends StatefulWidget {
  const _GradeSubmissionDialog({
    required this.submission,
    required this.maxScore,
  });

  final SubmissionModel submission;
  final double maxScore;

  @override
  State<_GradeSubmissionDialog> createState() => _GradeSubmissionDialogState();
}

class _GradeSubmissionDialogState extends State<_GradeSubmissionDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _scoreCtrl;
  late final TextEditingController _feedbackCtrl;

  @override
  void initState() {
    super.initState();
    _scoreCtrl = TextEditingController(
      text: widget.submission.score?.toString() ?? '',
    );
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

class _MethusClassAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const _MethusClassAppBar({
    required this.classModel,
    required this.tabBar,
    required this.scrollProgress,
  });

  final ClassModel classModel;
  final TabBar tabBar;
  final ValueListenable<double> scrollProgress;

  static const _bgSurface = Color(0xFFF7F8F7);
  static const _appBar = Color(0xFFDBEDDB);
  static const _forestGreen = Color(0xFF1B3B2E);
  static const _textPrimary = Color(0xFF111827);
  static const _textMuted = Color(0xFF6B7280);
  static const _cardBorder = Color(0xFFE2E8E4);

  static const double _topRowHeight = 68;

  @override
  Size get preferredSize =>
      Size.fromHeight(_topRowHeight + tabBar.preferredSize.height);

  @override
  Widget build(BuildContext context) {
    final subtitleText =
        '${classModel.name} • HK ${classModel.semester}${classModel.course != null ? ' • ${classModel.course!.name}' : ''}';

    final content = SafeArea(
      bottom: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: _topRowHeight,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Quay lại',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: _textPrimary,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 2),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _forestGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'm',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'serif',
                            height: 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Methus',
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              classModel.codeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 12,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          tabBar,
        ],
      ),
    );

    return ValueListenableBuilder<double>(
      valueListenable: scrollProgress,
      child: content,
      builder: (context, progress, child) {
        final currentColor = Color.lerp(_bgSurface, _appBar, progress)!;
        return Material(color: currentColor, child: child);
      },
    );
  }
}
