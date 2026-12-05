import 'dart:async';

import 'package:demo_app/screen/lecturer/class_detail/class_assignments_and_analytics_tabs.dart';
import 'package:demo_app/screen/lecturer/class_detail/class_students_tab.dart';
import 'package:demo_app/screen/lecturer/class_detail/student_picker_sheet.dart';
import 'package:demo_app/screen/lecturer/lecturer_assignment_detail_screen.dart';
import 'package:demo_app/screen/methus_floating_nav_bar.dart';
import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/student_excel_parser.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Màn hình chi tiết lớp học của Giảng viên (`/gv/lop`) đã được tách nhỏ theo module:
/// - Tab 0: [ClassStudentsTab]
/// - Tab 1: [ClassAssignmentsTab]
/// - Tab 2: [ClassAnalyticsTab]
class LecturerClassDetailScreen extends StatefulWidget {
  const LecturerClassDetailScreen({
    super.key,
    required this.classModel,
    required this.lecturerProfile,
    this.classStudentsService,
    this.assignmentsService,
    this.submissionsService,
    this.profilesService,
    this.onPickStudentExcelFile,
    this.onSaveTemplateFile,
  });

  final ClassModel classModel;
  final UserProfile lecturerProfile;
  final ClassStudentsService? classStudentsService;
  final AssignmentsService? assignmentsService;
  final SubmissionsService? submissionsService;
  final ProfilesService? profilesService;
  final Future<({String name, Uint8List bytes})?> Function()?
      onPickStudentExcelFile;
  final Future<bool> Function(Uint8List bytes, String fileName)?
      onSaveTemplateFile;

  static const String sampleExcelAssetPath = 'lib/assets/lecture_mssv.xlsx';
  static const String sampleExcelFileName = 'lecture_mssv.xlsx';

  @override
  State<LecturerClassDetailScreen> createState() =>
      _LecturerClassDetailScreenState();
}

class _LecturerClassDetailScreenState extends State<LecturerClassDetailScreen> {
  late final ClassStudentsService _classStudentsService;
  late final AssignmentsService _assignmentsService;
  late final SubmissionsService _submissionsService;
  late final ProfilesService _profilesService;

  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0);

  int _selectedTab = 0;
  List<ClassStudentModel> _allEnrollments = [];
  List<AssignmentModel> _assignments = [];
  List<SubmissionModel> _allSubmissions = [];
  bool _isLoading = true;
  bool _isImportingExcel = false;
  bool _isDownloadingTemplate = false;
  int _importProcessed = 0;
  int _importTotal = 0;

  List<ClassStudentModel> get _activeStudents =>
      _allEnrollments.where((e) => e.isActive).toList();

  List<ClassStudentModel> get _inactiveStudents =>
      _allEnrollments.where((e) => !e.isActive).toList();

  @override
  void initState() {
    super.initState();
    _classStudentsService =
        widget.classStudentsService ?? ClassStudentsService();
    _assignmentsService = widget.assignmentsService ?? AssignmentsService();
    _submissionsService = widget.submissionsService ?? SubmissionsService();
    _profilesService = widget.profilesService ?? ProfilesService();
    unawaited(_loadData());
  }

  @override
  void dispose() {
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

  Future<void> _importStudentsFromExcel() async {
    if (_isImportingExcel) return;

    ({String name, Uint8List bytes})? picked;
    try {
      if (widget.onPickStudentExcelFile != null) {
        picked = await widget.onPickStudentExcelFile!();
      } else {
        final file = await FilePicker.pickFile(
          dialogTitle: 'Chọn file Excel danh sách MSSV (.xlsx)',
          type: FileType.custom,
          allowedExtensions: const ['xlsx'],
        );
        if (file != null) {
          final bytes = await file.readAsBytes();
          picked = (name: file.name, bytes: bytes);
        }
      }
    } catch (error) {
      if (mounted) {
        showErrorMessageSnackBar(context, 'Không thể mở file Excel: $error');
      }
      return;
    }

    if (picked == null || !mounted) return;

    final List<String> studentCodes;
    try {
      studentCodes = parseStudentCodesFromXlsx(picked.bytes);
    } on FormatException catch (error) {
      if (mounted) showErrorMessageSnackBar(context, error.message);
      return;
    } catch (error) {
      if (mounted) {
        showErrorMessageSnackBar(context, 'Lỗi đọc file Excel: $error');
      }
      return;
    }

    if (studentCodes.isEmpty) {
      if (mounted) {
        showErrorMessageSnackBar(
          context,
          'Không tìm thấy mã số sinh viên hợp lệ nào trong file "${picked.name}".',
        );
      }
      return;
    }

    setState(() {
      _isImportingExcel = true;
      _importProcessed = 0;
      _importTotal = studentCodes.length;
    });

    var addedCount = 0;
    var reactivatedCount = 0;
    var alreadyCount = 0;
    final failedEntries = <({String code, String reason})>[];

    try {
      for (final code in studentCodes) {
        try {
          final result = await _classStudentsService.addStudentByCode(
            classId: widget.classModel.id,
            studentCode: code,
          );
          if (result.success) {
            if (result.alreadyEnrolled) {
              alreadyCount++;
            } else if (result.reactivated) {
              reactivatedCount++;
            } else {
              addedCount++;
            }
          } else {
            failedEntries.add((
              code: code,
              reason: result.errorMessage ?? 'Không tìm thấy sinh viên.',
            ));
          }
        } catch (error) {
          failedEntries.add((code: code, reason: error.toString()));
        }

        if (mounted) {
          setState(() => _importProcessed++);
        }
      }

      if (!mounted) return;
      await _loadData();
      if (!mounted) return;

      setState(() {
        _isImportingExcel = false;
        _importProcessed = 0;
        _importTotal = 0;
      });

      final totalSuccess = addedCount + reactivatedCount;
      if (failedEntries.isEmpty) {
        final summaryParts = <String>[
          if (totalSuccess > 0) 'đã thêm $totalSuccess sinh viên',
          if (alreadyCount > 0) '$alreadyCount sinh viên đã có trong lớp',
        ];
        final summary = summaryParts.isEmpty
            ? 'Đã xử lý ${studentCodes.length} MSSV từ "${picked.name}".'
            : 'Nhập "${picked.name}" thành công: ${summaryParts.join(', ')}.';
        showInfoSnackBar(context, summary);
      } else {
        await showDialog<void>(
          context: context,
          builder: (_) => ExcelImportSummaryDialog(
            fileName: picked!.name,
            totalCount: studentCodes.length,
            addedCount: totalSuccess,
            alreadyCount: alreadyCount,
            failedEntries: failedEntries,
          ),
        );
      }
    } finally {
      if (mounted && _isImportingExcel) {
        setState(() {
          _isImportingExcel = false;
          _importProcessed = 0;
          _importTotal = 0;
        });
      }
    }
  }

  Future<void> _downloadSampleTemplate() async {
    if (_isDownloadingTemplate) return;
    setState(() => _isDownloadingTemplate = true);
    try {
      final data = await DefaultAssetBundle.of(context).load(
        LecturerClassDetailScreen.sampleExcelAssetPath,
      );
      final bytes = data.buffer.asUint8List();

      bool saved;
      if (widget.onSaveTemplateFile != null) {
        saved = await widget.onSaveTemplateFile!(
          bytes,
          LecturerClassDetailScreen.sampleExcelFileName,
        );
      } else {
        final uri = await FilePicker.saveFile(
          fileName: LecturerClassDetailScreen.sampleExcelFileName,
          bytes: bytes,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
        saved = uri != null;
      }

      if (mounted && saved) {
        showInfoSnackBar(
          context,
          'Đã tải file mẫu ${LecturerClassDetailScreen.sampleExcelFileName}.',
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

  Future<void> _openStudentPickerDialog() async {
    final activeIds = _activeStudents.map((e) => e.studentId).toSet();
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StudentPickerSheet(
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
        ({
          String title,
          String description,
          double maxScore,
          DateTime? dueDate,
        })>(
      context: context,
      builder: (_) => AssignmentFormDialog(existing: existing),
    );

    if (result == null) return;
    try {
      if (existing == null) {
        final created = await _assignmentsService.create(
          classId: widget.classModel.id,
          title: result.title,
          description: result.description,
          dueDate: result.dueDate,
          maxScore: result.maxScore,
        );
        if (mounted) showInfoSnackBar(context, 'Đã tạo bài tập mới.');
        await _loadData();
        if (mounted) {
          _openAssignmentDetail(created);
        }
        return;
      } else {
        final prevConfig = AssignmentExamConfig.fromAssignment(existing);
        final mergedDescription = prevConfig
            .copyWith(
              note: result.description,
              closeAt: result.dueDate,
              clearCloseAt: result.dueDate == null,
            )
            .encodeDescription();
        await _assignmentsService.update(
          existing.id,
          title: result.title,
          description: mergedDescription,
          dueDate: result.dueDate,
          clearDueDate: result.dueDate == null,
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

  void _openAssignmentDetail(AssignmentModel assignment) {
    unawaited(
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => LecturerAssignmentDetailScreen(
                assignment: assignment,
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
    final isAssignmentsTab = _selectedTab == 1;
    final cls = widget.classModel;
    final subtitleText =
        '${cls.name} • HK ${cls.semester}${cls.course != null ? ' • ${cls.course!.name}' : ''}';

    return Scaffold(
      backgroundColor: MethusSubpageAppBar.bgSurface,
      extendBody: true,
      appBar: MethusSubpageAppBar(
        title: cls.codeLabel,
        subtitle: subtitleText,
        scrollProgress: _scrollProgress,
      ),
      floatingActionButton: isAssignmentsTab
          ? FloatingActionButton.extended(
              onPressed: () => _openAssignmentDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Tạo bài tập'),
            )
          : null,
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
          MethusNavItem(
            icon: Icons.people_outline,
            selectedIcon: Icons.people,
            label: 'Sinh viên (${_activeStudents.length})',
          ),
          MethusNavItem(
            icon: Icons.assignment_outlined,
            selectedIcon: Icons.assignment,
            label: 'Bài tập (${_assignments.length})',
          ),
          const MethusNavItem(
            icon: Icons.insights_outlined,
            selectedIcon: Icons.insights,
            label: 'Năng lực lớp',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: IndexedStack(
                index: _selectedTab,
                children: [
                  ClassStudentsTab(
                    activeStudents: _activeStudents,
                    inactiveStudents: _inactiveStudents,
                    isImportingExcel: _isImportingExcel,
                    isDownloadingTemplate: _isDownloadingTemplate,
                    importProcessed: _importProcessed,
                    importTotal: _importTotal,
                    onRefresh: _loadData,
                    onOpenStudentPicker: _openStudentPickerDialog,
                    onImportExcel: _importStudentsFromExcel,
                    onDownloadTemplate: _downloadSampleTemplate,
                    onRemoveStudent: _removeStudent,
                    onRestoreStudent: _restoreStudent,
                  ),
                  ClassAssignmentsTab(
                    assignments: _assignments,
                    allSubmissions: _allSubmissions,
                    activeStudentCount: _activeStudents.length,
                    onRefresh: _loadData,
                    onOpenDetail: _openAssignmentDetail,
                    onEdit: (a) => unawaited(_openAssignmentDialog(existing: a)),
                    onDelete: (a) => unawaited(_deleteAssignment(a)),
                  ),
                  ClassAnalyticsTab(
                    classModel: cls,
                    activeStudentCount: _activeStudents.length,
                    assignments: _assignments,
                    allSubmissions: _allSubmissions,
                  ),
                ],
              ),
            ),
    );
  }
}
