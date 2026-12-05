import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Tab "Kíp thi" của Giảng viên:
/// - Chọn thời gian mở kíp thi (`Từ ... Đến ...`) + giao thời gian làm bài (phút).
/// - Tải file mẫu `cauhoi_mau.docx` & nhập đề trắc nghiệm từ file Word.
/// - Xem danh sách câu hỏi đã nhập.
class LecturerExamSessionTab extends StatelessWidget {
  const LecturerExamSessionTab({
    super.key,
    required this.examConfig,
    required this.openAtDraft,
    required this.closeAtDraft,
    required this.durationController,
    required this.isSavingSchedule,
    required this.isImportingDocx,
    required this.isDownloadingTemplate,
    required this.onPickOpenAt,
    required this.onClearOpenAt,
    required this.onPickCloseAt,
    required this.onClearCloseAt,
    required this.onSelectPresetDuration,
    required this.onSaveSchedule,
    required this.onImportDocx,
    required this.onDownloadTemplate,
  });

  final AssignmentExamConfig examConfig;
  final DateTime? openAtDraft;
  final DateTime? closeAtDraft;
  final TextEditingController durationController;
  final bool isSavingSchedule;
  final bool isImportingDocx;
  final bool isDownloadingTemplate;
  final VoidCallback onPickOpenAt;
  final VoidCallback? onClearOpenAt;
  final VoidCallback onPickCloseAt;
  final VoidCallback? onClearCloseAt;
  final ValueChanged<int> onSelectPresetDuration;
  final VoidCallback onSaveSchedule;
  final VoidCallback onImportDocx;
  final VoidCallback onDownloadTemplate;

  static const _presetMinutes = [15, 30, 45, 60, 90];

  ({String label, Color bg, Color fg}) _scheduleStatusBadge() {
    final now = DateTime.now();
    if (openAtDraft == null || closeAtDraft == null) {
      return (
        label: 'Chưa mở lịch',
        bg: const Color(0xFFF3F4F6),
        fg: MethusSubpageAppBar.textMuted,
      );
    }
    if (now.isBefore(openAtDraft!)) {
      return (
        label: 'Sắp mở',
        bg: const Color(0xFFFEF3C7),
        fg: const Color(0xFFB45309),
      );
    }
    if (now.isAfter(closeAtDraft!)) {
      return (
        label: 'Đã đóng',
        bg: const Color(0xFFFEE2E2),
        fg: const Color(0xFFB91C1C),
      );
    }
    return (
      label: 'Đang mở',
      bg: const Color(0xFFDCFCE7),
      fg: const Color(0xFF15803D),
    );
  }

  @override
  Widget build(BuildContext context) {
    final badge = _scheduleStatusBadge();
    final questions = examConfig.questions;
    final parsedDraftDuration = int.tryParse(durationController.text.trim());
    final hasUnsavedSchedule =
        openAtDraft != examConfig.openAt ||
        closeAtDraft != examConfig.closeAt ||
        parsedDraftDuration != examConfig.durationMinutes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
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
                  const Icon(
                    Icons.schedule_rounded,
                    color: MethusSubpageAppBar.forestGreen,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Thời gian mở kíp thi',
                      style: TextStyle(
                        color: MethusSubpageAppBar.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badge.bg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge.label,
                      style: TextStyle(
                        color: badge.fg,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _DateTimeFieldTile(
                prefixLabel: 'Từ',
                valueText: openAtDraft == null
                    ? 'Chọn ngày & giờ mở kíp thi'
                    : formatDateTimeVi(openAtDraft),
                hasValue: openAtDraft != null,
                onTap: onPickOpenAt,
                onClear: onClearOpenAt,
              ),
              const SizedBox(height: 10),
              _DateTimeFieldTile(
                prefixLabel: 'Đến',
                valueText: closeAtDraft == null
                    ? 'Chọn ngày & giờ đóng kíp thi'
                    : formatDateTimeVi(closeAtDraft),
                hasValue: closeAtDraft != null,
                onTap: onPickCloseAt,
                onClear: onClearCloseAt,
              ),
              const SizedBox(height: 14),
              const Text(
                'Thời gian làm bài (phút)',
                style: TextStyle(
                  color: MethusSubpageAppBar.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: durationController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: 'Nhập số phút làm bài (VD: 45)',
                  prefixIcon: const Icon(Icons.timer_outlined, size: 19),
                  suffixText: 'phút',
                  isDense: true,
                  filled: true,
                  fillColor: const Color(0xFFF9FAFB),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: MethusSubpageAppBar.cardBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: MethusSubpageAppBar.cardBorder,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final mins in _presetMinutes)
                    ChoiceChip(
                      label: Text('$mins phút'),
                      selected: parsedDraftDuration == mins,
                      onSelected: (_) => onSelectPresetDuration(mins),
                      selectedColor: const Color(0xFFDBEDDB),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: parsedDraftDuration == mins
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: MethusSubpageAppBar.forestGreen,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 44,
                child: FilledButton.icon(
                  onPressed: isSavingSchedule ? null : onSaveSchedule,
                  style: FilledButton.styleFrom(
                    backgroundColor: MethusSubpageAppBar.forestGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: isSavingSchedule
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_outlined, size: 18),
                  label: Text(
                    hasUnsavedSchedule
                        ? 'Lưu thời gian kíp thi *'
                        : 'Lưu thời gian kíp thi',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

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
                  const Expanded(
                    child: Text(
                      'Đề trắc nghiệm của kíp thi',
                      style: TextStyle(
                        color: MethusSubpageAppBar.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (questions.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDF6ED),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${questions.length} câu hỏi',
                        style: const TextStyle(
                          color: MethusSubpageAppBar.forestGreen,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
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
                          onTap: isImportingDocx ? null : onImportDocx,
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
                                  child: isImportingDocx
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
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Nhập đề trắc nghiệm từ file Word',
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
                                        isImportingDocx
                                            ? 'Đang đọc câu hỏi...'
                                            : (examConfig.sourceFileName != null
                                                  ? 'Đã tải: ${examConfig.sourceFileName}'
                                                  : 'Chọn file Word (.docx)'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: MethusSubpageAppBar.textMuted,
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
        const SizedBox(height: 18),

        Text(
          'Danh sách câu hỏi (${questions.length})',
          style: const TextStyle(
            color: MethusSubpageAppBar.textPrimary,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        if (questions.isEmpty)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MethusSubpageAppBar.cardBorder),
            ),
            padding: const EdgeInsets.all(20),
            child: const Text(
              'Chưa có câu hỏi nào được tải lên.\n'
              'Nhấn "Tải file mẫu" (cauhoi_mau.docx), soạn câu hỏi theo mẫu (đánh dấu * vào phương án đúng; với câu Đúng/Sai thì đánh dấu * ở các ý Đúng) rồi nhấn "Nhập đề trắc nghiệm từ file Word".',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: MethusSubpageAppBar.textMuted,
                height: 1.45,
              ),
            ),
          )
        else
          ...questions.map(_buildQuestionPreviewCard),
      ],
    );
  }

  Widget _buildQuestionPreviewCard(ExamQuestion q) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MethusSubpageAppBar.cardBorder),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Câu ${q.number}. ',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: MethusSubpageAppBar.forestGreen,
                        ),
                      ),
                      TextSpan(
                        text: q.question,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: MethusSubpageAppBar.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 14.5, height: 1.35),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: q.isTrueFalse
                      ? const Color(0xFFEDF6ED)
                      : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  q.isTrueFalse ? 'Đúng / Sai' : 'Trắc nghiệm',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: q.isTrueFalse
                        ? MethusSubpageAppBar.forestGreen
                        : MethusSubpageAppBar.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final opt in q.options)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: opt.isCorrect
                    ? const Color(0xFFEDF6ED)
                    : (q.isTrueFalse
                          ? const Color(0xFFFEF2F2)
                          : const Color(0xFFF9FAFB)),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: opt.isCorrect
                      ? const Color(0xFF86EFAC)
                      : (q.isTrueFalse
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFFE5E7EB)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: opt.isCorrect
                          ? const Color(0xFF16A34A)
                          : (q.isTrueFalse
                                ? const Color(0xFFDC2626)
                                : Colors.white),
                      border: Border.all(
                        color: opt.isCorrect
                            ? const Color(0xFF16A34A)
                            : (q.isTrueFalse
                                  ? const Color(0xFFDC2626)
                                  : MethusSubpageAppBar.cardBorder),
                      ),
                    ),
                    child: Text(
                      opt.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: (opt.isCorrect || q.isTrueFalse)
                            ? Colors.white
                            : MethusSubpageAppBar.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      opt.text,
                      style: TextStyle(
                        color: MethusSubpageAppBar.textPrimary,
                        fontSize: 13.5,
                        fontWeight: (opt.isCorrect || q.isTrueFalse)
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (q.isTrueFalse)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: opt.isCorrect
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        opt.isCorrect ? 'Đúng' : 'Sai',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: opt.isCorrect
                              ? const Color(0xFF15803D)
                              : const Color(0xFFB91C1C),
                        ),
                      ),
                    )
                  else if (opt.isCorrect)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF16A34A),
                      size: 18,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DateTimeFieldTile extends StatelessWidget {
  const _DateTimeFieldTile({
    required this.prefixLabel,
    required this.valueText,
    required this.hasValue,
    required this.onTap,
    this.onClear,
  });

  final String prefixLabel;
  final String valueText;
  final bool hasValue;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF9FAFB),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: MethusSubpageAppBar.cardBorder),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 38,
                child: Text(
                  '$prefixLabel:',
                  style: const TextStyle(
                    color: MethusSubpageAppBar.forestGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: MethusSubpageAppBar.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  valueText,
                  style: TextStyle(
                    color: hasValue
                        ? MethusSubpageAppBar.textPrimary
                        : MethusSubpageAppBar.textMuted,
                    fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                    fontSize: 13.5,
                  ),
                ),
              ),
              if (onClear != null)
                InkWell(
                  onTap: onClear,
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: MethusSubpageAppBar.textMuted,
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.edit_calendar_outlined,
                  size: 18,
                  color: MethusSubpageAppBar.forestGreen,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
