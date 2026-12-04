import 'dart:async';

import 'package:demo_app/screen/student/student_class_detail_screen.dart';
import 'package:demo_app/screen/student/student_practice_flow_screen.dart';
import 'package:demo_app/screen/student/student_wrong_questions_screen.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Không gian Sinh viên (`/sv/*`) theo sơ đồ F01 & F02:
/// - Lần đầu: Khảo sát nhanh (Chọn Giải tích / Đại số — có thể bỏ qua).
/// - Tab 0 (`/sv`): Dashboard Sinh viên (MSSV tự tăng, hôm nay học gì, tiến độ, chuỗi, bài lớp).
/// - Tab 1 (`/sv/kho` · `/sv/luyen-thi`): Kho đề & Luyện thi (Thường / Tập trung -> luồng F02).
/// - Tab 2 (`/sv/lop`): Lớp học đã được giảng viên thêm vào (`class_students`).
/// - Tab 3 (`/sv/cau-sai`): Câu sai AI & Hỏi đáp.
class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({
    super.key,
    required this.profile,
    required this.onSignOut,
    required this.onProfileUpdated,
    this.warning,
    this.classStudentsService,
    this.profilesService,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;
  final Future<void> Function() onProfileUpdated;
  final String? warning;
  final ClassStudentsService? classStudentsService;
  final ProfilesService? profilesService;

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  static const _studentGreen = Color(0xFF16A34A);

  late final ClassStudentsService _classStudentsService;
  late final ProfilesService _profilesService;

  int _navIndex = 0;
  String _selectedSubjectFilter = 'Tất cả';
  bool _focusMode = false;
  final Set<String> _surveyDraft = {'Giải tích 1'};

  List<ClassStudentModel> _enrollments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _classStudentsService =
        widget.classStudentsService ?? ClassStudentsService();
    _profilesService = widget.profilesService ?? ProfilesService();
    unawaited(_loadClasses());
  }

  Future<void> _loadClasses() async {
    setState(() => _isLoading = true);
    try {
      final list = await _classStudentsService.getClassesForStudent(
        widget.profile.id,
      );
      if (!mounted) return;
      setState(() {
        _enrollments = list;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _editName() async {
    final nameCtrl = TextEditingController(text: widget.profile.fullName);
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Cập nhật họ và tên'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'Họ và tên'),
            validator: (v) => v == null || v.trim().isEmpty
                ? 'Vui lòng nhập họ và tên'
                : null,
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
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    final newName = nameCtrl.text;
    nameCtrl.dispose();

    if (saved != true) return;
    try {
      await _profilesService.update(widget.profile.id, fullName: newName);
      if (mounted) showInfoSnackBar(context, 'Đã cập nhật họ và tên.');
      await widget.onProfileUpdated();
    } catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error);
    }
  }

  Future<void> _copyStudentCode() async {
    final code = widget.profile.studentCode;
    if (code == null) return;
    await Clipboard.setData(ClipboardData(text: code.toString()));
    if (mounted) showInfoSnackBar(context, 'Đã sao chép MSSV: $code');
  }

  void _openPracticeF02({String topic = 'Giới hạn'}) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StudentPracticeFlowScreen(
            studentProfile: widget.profile,
            initialTopic: topic,
            initialFocusMode: _focusMode,
            onOpenWrongQuestions: () {
              if (mounted) setState(() => _navIndex = 3);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = LearningHubStore.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sinh viên'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Tải lại lớp học',
            onPressed: _isLoading ? null : _loadClasses,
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
            label: 'Tổng quan',
          ),
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz),
            label: 'Kho đề',
          ),
          NavigationDestination(
            icon: Icon(Icons.class_outlined),
            selectedIcon: Icon(Icons.class_),
            label: 'Lớp học',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            selectedIcon: Icon(Icons.auto_stories),
            label: 'Câu sai',
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return switch (_navIndex) {
            0 => _buildDashboardTab(context, store),
            1 => _buildExamBankTab(context, store),
            2 => _buildClassesTab(context),
            _ => StudentWrongQuestionsView(
              studentProfile: widget.profile,
              onRetryTopic: (topic) => _openPracticeF02(topic: topic),
            ),
          };
        },
      ),
    );
  }

  Widget _buildDashboardTab(BuildContext context, LearningHubStore store) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final studentCode = widget.profile.studentCodeText;

    return RefreshIndicator(
      onRefresh: _loadClasses,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.warning != null) ...[
            Material(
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
            const SizedBox(height: 12),
          ],
          // Khảo sát nhanh lần đầu (có thể bỏ qua) theo sơ đồ F01
          if (!store.surveyCompleted) ...[
            Card(
              color: const Color(0xFFF0FDF4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: _studentGreen, width: 1),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.explore_outlined, color: _studentGreen),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Khảo sát nhanh (Lần đầu)',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: _studentGreen,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: store.skipSurvey,
                          child: const Text('Bỏ qua'),
                        ),
                      ],
                    ),
                    const Text('Chọn môn bạn muốn ưu tiên ôn tập:'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: ['Giải tích 1', 'Giải tích 2', 'Đại số tuyến tính']
                          .map((subj) {
                            final selected = _surveyDraft.contains(subj);
                            return FilterChip(
                              label: Text(subj),
                              selected: selected,
                              onSelected: (v) {
                                setState(() {
                                  if (v) {
                                    _surveyDraft.add(subj);
                                  } else {
                                    _surveyDraft.remove(subj);
                                  }
                                });
                              },
                            );
                          })
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _studentGreen,
                      ),
                      onPressed: () => store.completeSurvey(_surveyDraft),
                      child: const Text('Lưu mục tiêu học tập'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          // Thẻ thông tin Sinh viên & MSSV
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: _studentGreen.withValues(alpha: 0.14),
                        child: Text(
                          widget.profile.fullName.isNotEmpty
                              ? widget.profile.fullName[0].toUpperCase()
                              : 'S',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: _studentGreen,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.profile.fullName,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              widget.profile.email,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Sửa tên',
                        onPressed: _editName,
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer.withValues(
                        alpha: 0.6,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.badge_outlined,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MSSV tự động (đưa cho giảng viên để vào lớp)',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                              Text(
                                studentCode,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 3,
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sao chép MSSV',
                          onPressed: widget.profile.studentCode == null
                              ? null
                              : _copyStudentCode,
                          icon: const Icon(Icons.copy),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Hôm nay học gì · Chuỗi · Tiến độ
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.local_fire_department_outlined,
                          color: Color(0xFFEA580C),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${store.studyStreakDays} ngày',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text('Chuỗi học liên tiếp'),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.class_outlined, color: _studentGreen),
                        const SizedBox(height: 6),
                        Text(
                          '${_enrollments.length} lớp',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text('Lớp đang tham gia'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Hôm nay học gì • Tiến độ nắm vững',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _openPracticeF02(),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Luyện F02'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...store.masteryBySubject.entries.map((entry) {
                    final pct = (entry.value * 100).round();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(entry.key),
                              Text(
                                '$pct%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: entry.value,
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(6),
                            color: _studentGreen,
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Lớp học của tôi (${_enrollments.length})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _navIndex = 2),
                child: const Text('Xem tất cả'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._buildEnrollmentCards(context),
        ],
      ),
    );
  }

  Widget _buildExamBankTab(BuildContext context, LearningHubStore store) {
    final theme = Theme.of(context);
    final approvedExams = store.examBank.where((e) {
      if (!e.isApprovedByLecturer) return false;
      if (_selectedSubjectFilter == 'Tất cả') return true;
      return e.subject == _selectedSubjectFilter;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Kho đề & Luyện thi (/sv/kho · /sv/luyen-thi)',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('Chế độ Thường'),
              icon: Icon(Icons.menu_book_outlined),
            ),
            ButtonSegment(
              value: true,
              label: Text('Chế độ Tập trung'),
              icon: Icon(Icons.timer_outlined),
            ),
          ],
          selected: {_focusMode},
          onSelectionChanged: (v) => setState(() => _focusMode = v.first),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              'Tất cả',
              'Giải tích 1',
              'Giải tích 2',
              'Đại số tuyến tính',
            ].map((subject) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(subject),
                  selected: _selectedSubjectFilter == subject,
                  onSelected: (_) =>
                      setState(() => _selectedSubjectFilter = subject),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (approvedExams.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Chưa có đề nào được giảng viên duyệt mở ở mục này.'),
            ),
          )
        else
          ...approvedExams.map(
            (exam) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _studentGreen.withValues(alpha: 0.14),
                    foregroundColor: _studentGreen,
                    child: const Icon(Icons.functions_rounded),
                  ),
                  title: Text(
                    exam.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${exam.subject} • ${exam.topic} • ${exam.durationMinutes} phút • ${exam.questionCount} câu',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () => _openPracticeF02(topic: exam.topic),
                    child: const Text('Luyện'),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildClassesTab(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadClasses,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Lớp học & Bài tập (/sv/lop)',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ..._buildEnrollmentCards(context),
        ],
      ),
    );
  }

  List<Widget> _buildEnrollmentCards(BuildContext context) {
    if (_isLoading) {
      return const [
        Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: CircularProgressIndicator(),
          ),
        ),
      ];
    }

    if (_enrollments.isEmpty) {
      return const [
        Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Bạn chưa được thêm vào lớp học nào.\nHãy cung cấp MSSV ở mục Tổng quan cho giảng viên.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ];
    }

    return _enrollments.map((enrollment) {
      final cls = enrollment.classInfo;
      if (cls == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: _studentGreen.withValues(alpha: 0.14),
              foregroundColor: _studentGreen,
              child: Text(
                cls.classCode?.toString() ??
                    (cls.name.isNotEmpty ? cls.name[0].toUpperCase() : 'L'),
              ),
            ),
            title: Text(
              cls.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              [
                cls.codeLabel,
                'HK: ${cls.semester}',
                if (cls.room != null && cls.room!.isNotEmpty)
                  'Phòng: ${cls.room}',
                if (cls.course != null) cls.course!.name,
              ].join(' • '),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              unawaited(
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => StudentClassDetailScreen(
                      classModel: cls,
                      studentProfile: widget.profile,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }).toList();
  }
}
