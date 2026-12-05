import 'dart:async';

import 'package:demo_app/screen/account_settings_screen.dart';
import 'package:demo_app/screen/methus_floating_nav_bar.dart';
import 'package:demo_app/screen/methus_user_app_bar.dart';
import 'package:demo_app/screen/student/student_class_detail_screen.dart';
import 'package:demo_app/screen/student/student_practice_flow_screen.dart';
import 'package:demo_app/screen/student/student_wrong_questions_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Không gian Sinh viên (`/sv/*`) theo sơ đồ F01 & F02:
/// - Lần đầu: Khảo sát nhanh (Chọn Giải tích / Đại số — có thể bỏ qua).
/// - Tab 0 (`/sv`): Dashboard Sinh viên (MSSV tự tăng, hôm nay học gì, tiến độ, chuỗi, bài lớp).
/// - Tab 1 (`/sv/kho` · `/sv/luyen-thi`): Kho đề & Luyện thi (Thường / Tập trung -> luồng F02).
/// - Tab 2 (`/sv/lop`): Lớp học đã được giảng viên thêm vào (`class_students`).
/// - Tab 3 (`/sv/cau-sai`): Câu sai theo lớp học & bài làm.
class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({
    super.key,
    required this.profile,
    required this.onSignOut,
    required this.onProfileUpdated,
    this.warning,
    this.classStudentsService,
    this.profilesService,
    this.assignmentsService,
    this.submissionsService,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;
  final Future<void> Function() onProfileUpdated;
  final String? warning;
  final ClassStudentsService? classStudentsService;
  final ProfilesService? profilesService;
  final AssignmentsService? assignmentsService;
  final SubmissionsService? submissionsService;

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  static const _studentGreen = Color(0xFF16A34A);
  static const _scrollTransitionDistance = 80.0;

  late final ClassStudentsService _classStudentsService;
  late final ProfilesService _profilesService;
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0.0);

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

  @override
  void dispose() {
    _scrollProgress.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final t = (notification.metrics.pixels / _scrollTransitionDistance).clamp(
      0.0,
      1.0,
    );
    if ((t - _scrollProgress.value).abs() > 0.005 || t == 0.0 || t == 1.0) {
      _scrollProgress.value = t;
    }
    return false;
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
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _EditNameDialog(initialName: widget.profile.fullName),
    );

    if (newName == null) return;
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

  void _openSettings() {
    unawaited(
      Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => AccountSettingsScreen(
            profile: widget.profile,
            profilesService: _profilesService,
            onProfileUpdated: widget.onProfileUpdated,
            onSignOut: widget.onSignOut,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = LearningHubStore.instance;

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFFF7F8F7),
      appBar: MethusUserAppBar(
        profile: widget.profile,
        roleTitle: 'Sinh viên',
        isRefreshing: _isLoading,
        scrollProgress: _scrollProgress,
        onRefresh: _loadClasses,
        onOpenSettings: _openSettings,
        onSignOut: widget.onSignOut,
      ),
      bottomNavigationBar: MethusFloatingNavBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (idx) {
          // Mục "Cài đặt" (index 4) mở màn hình Cài đặt tài khoản thay vì đổi tab.
          if (idx == 4) {
            _openSettings();
            return;
          }
          _scrollProgress.value = 0.0;
          setState(() => _navIndex = idx);
        },
        items: const [
          MethusNavItem(
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            label: 'Tổng quan',
          ),
          MethusNavItem(
            icon: Icons.quiz_outlined,
            selectedIcon: Icons.quiz,
            label: 'Kho đề',
          ),
          MethusNavItem(
            icon: Icons.class_outlined,
            selectedIcon: Icons.class_,
            label: 'Lớp học',
          ),
          MethusNavItem(
            icon: Icons.auto_stories_outlined,
            selectedIcon: Icons.auto_stories,
            label: 'Câu sai',
          ),
          MethusNavItem(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings,
            label: 'Cài đặt',
          ),
        ],
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            return switch (_navIndex) {
              0 => _buildDashboardTab(context, store),
              1 => _buildExamBankTab(context, store),
              2 => _buildClassesTab(context),
              _ => StudentWrongQuestionsView(
                studentProfile: widget.profile,
                enrollments: _enrollments,
                isLoadingClasses: _isLoading,
                onRefreshClasses: _loadClasses,
                assignmentsService: widget.assignmentsService,
                submissionsService: widget.submissionsService,
              ),
            };
          },
        ),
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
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
                        backgroundImage:
                            widget.profile.avatarUrl != null &&
                                widget.profile.avatarUrl!.trim().isNotEmpty
                            ? NetworkImage(widget.profile.avatarUrl!)
                            : null,
                        child:
                            widget.profile.avatarUrl != null &&
                                widget.profile.avatarUrl!.trim().isNotEmpty
                            ? null
                            : Text(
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
        children: [
          Text(
            'Lớp học',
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

    final validEnrollments = _enrollments
        .where((enrollment) => enrollment.classInfo != null)
        .toList();

    return validEnrollments.asMap().entries.map((entry) {
      final orderNumber = entry.key + 1;
      final enrollment = entry.value;
      final cls = enrollment.classInfo!;
      final courseName = cls.course?.name.trim() ?? '';
      final titleText = courseName.isNotEmpty ? courseName : cls.name;
      final hasRoom = cls.room != null && cls.room!.trim().isNotEmpty;

      Widget infoLine(String label, String value) {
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

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            leading: CircleAvatar(
              backgroundColor: _studentGreen.withValues(alpha: 0.14),
              foregroundColor: _studentGreen,
              child: Text('$orderNumber'),
            ),
            title: Text(
              titleText,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  infoLine('Mã lớp:', cls.codeLabel),
                  infoLine('Tên lớp:', cls.name),
                  infoLine('Học kì:', cls.semester),
                  if (hasRoom) infoLine('Phòng:', cls.room!.trim()),
                ],
              ),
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

class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cập nhật họ và tên'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _nameCtrl,
          decoration: const InputDecoration(labelText: 'Họ và tên'),
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'Vui lòng nhập họ và tên' : null,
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
              Navigator.of(context).pop(_nameCtrl.text);
            }
          },
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
