import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:flutter/material.dart';

/// Tab "Sinh viên" trong màn hình chi tiết lớp học của Giảng viên:
/// - Nhập danh sách lớp từ file Excel MSSV (`.xlsx`) & tải file mẫu.
/// - Tìm sinh viên thủ công (`Tìm SV`).
/// - Danh sách sinh viên đang học và danh sách đã xoá / rút lớp.
class ClassStudentsTab extends StatelessWidget {
  const ClassStudentsTab({
    super.key,
    required this.activeStudents,
    required this.inactiveStudents,
    required this.isImportingExcel,
    required this.isDownloadingTemplate,
    required this.importProcessed,
    required this.importTotal,
    required this.onRefresh,
    required this.onOpenStudentPicker,
    required this.onImportExcel,
    required this.onDownloadTemplate,
    required this.onRemoveStudent,
    required this.onRestoreStudent,
  });

  final List<ClassStudentModel> activeStudents;
  final List<ClassStudentModel> inactiveStudents;
  final bool isImportingExcel;
  final bool isDownloadingTemplate;
  final int importProcessed;
  final int importTotal;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenStudentPicker;
  final VoidCallback onImportExcel;
  final VoidCallback onDownloadTemplate;
  final ValueChanged<ClassStudentModel> onRemoveStudent;
  final ValueChanged<ClassStudentModel> onRestoreStudent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MethusSubpageAppBar.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Thêm sinh viên vào lớp bằng MSSV',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: MethusSubpageAppBar.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: isImportingExcel ? null : onOpenStudentPicker,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: MethusSubpageAppBar.forestGreen,
                        side: const BorderSide(
                          color: MethusSubpageAppBar.cardBorder,
                        ),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: const Text(
                        'Tìm SV',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Material(
                          color: const Color(0xFFEDF6ED),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: isImportingExcel ? null : onImportExcel,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFB7D8BA),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: MethusSubpageAppBar.forestGreen,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: isImportingExcel
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.upload_file_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Nhập danh sách lớp bằng mã số sinh viên',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color:
                                                MethusSubpageAppBar.forestGreen,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            height: 1.25,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isImportingExcel
                                              ? 'Đang nhập $importProcessed/$importTotal MSSV...'
                                              : 'Chọn file Excel (.xlsx)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color:
                                                MethusSubpageAppBar.textMuted,
                                            fontSize: 11.5,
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
                      const SizedBox(width: 10),
                      Material(
                        color: const Color(0xFFF7F9F7),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: isDownloadingTemplate
                              ? null
                              : onDownloadTemplate,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 96),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: MethusSubpageAppBar.cardBorder,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isDownloadingTemplate)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: MethusSubpageAppBar.forestGreen,
                                    ),
                                  )
                                else
                                  const Icon(
                                    Icons.download_rounded,
                                    color: MethusSubpageAppBar.forestGreen,
                                    size: 20,
                                  ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Tải file mẫu',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: MethusSubpageAppBar.forestGreen,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
                  'Chưa có sinh viên nào trong lớp.\nNhập file Excel MSSV hoặc nhấn "Tìm SV" để thêm sinh viên.',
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
                      onPressed: () => onRemoveStudent(item),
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
                      onPressed: () => onRestoreStudent(item),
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
}

/// Hộp thoại tổng hợp kết quả nhập file Excel MSSV khi có mã lỗi.
class ExcelImportSummaryDialog extends StatelessWidget {
  const ExcelImportSummaryDialog({
    super.key,
    required this.fileName,
    required this.totalCount,
    required this.addedCount,
    required this.alreadyCount,
    required this.failedEntries,
  });

  final String fileName;
  final int totalCount;
  final int addedCount;
  final int alreadyCount;
  final List<({String code, String reason})> failedEntries;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Kết quả nhập danh sách MSSV'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'File: $fileName',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text('• Tổng MSSV đọc được: $totalCount'),
            Text('• Đã thêm vào lớp: $addedCount'),
            if (alreadyCount > 0) Text('• Đã có trong lớp: $alreadyCount'),
            Text('• Không thành công: ${failedEntries.length}'),
            const SizedBox(height: 12),
            const Text(
              'Chi tiết MSSV lỗi:',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            for (final item in failedEntries.take(15))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• ${item.code}: ${item.reason}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFFB91C1C),
                  ),
                ),
              ),
            if (failedEntries.length > 15)
              Text(
                '... và ${failedEntries.length - 15} MSSV khác.',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
