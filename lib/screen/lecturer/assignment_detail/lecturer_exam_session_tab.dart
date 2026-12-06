import 'package:demo_app/screen/methus_subpage_app_bar.dart';
import 'package:demo_app/utils/exam_models.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:demo_app/widgets/latex_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Tab "Kíp thi" của Giảng viên, gồm 2 mục lớn có thể mở rộng / thu gọn (`>`):
/// 1. **Cấu hình đề thi** (`>`): 1 form duy nhất gồm Cấu hình thời gian, Tải câu hỏi, Đảo câu hỏi & Số câu Trắc nghiệm / Đúng Sai.
/// 2. **Danh sách câu hỏi** (`>`).
class LecturerExamSessionTab extends StatefulWidget {
  const LecturerExamSessionTab({
    super.key,
    required this.examConfig,
    required this.maxScore,
    required this.openAtDraft,
    required this.closeAtDraft,
    required this.durationController,
    required this.singleChoiceCountController,
    required this.trueFalseCountController,
    required this.shuffleQuestionsDraft,
    required this.isSavingSchedule,
    required this.isImportingDocx,
    required this.isDownloadingTemplate,
    required this.onPickOpenAt,
    required this.onClearOpenAt,
    required this.onPickCloseAt,
    required this.onClearCloseAt,
    required this.onSelectPresetDuration,
    required this.onToggleShuffle,
    required this.onQuestionCountsChanged,
    required this.onSaveSchedule,
    required this.onImportDocx,
    required this.onAppendDocx,
    required this.onDownloadTemplate,
  });

  final AssignmentExamConfig examConfig;
  final double maxScore;
  final DateTime? openAtDraft;
  final DateTime? closeAtDraft;
  final TextEditingController durationController;
  final TextEditingController singleChoiceCountController;
  final TextEditingController trueFalseCountController;
  final bool shuffleQuestionsDraft;
  final bool isSavingSchedule;
  final bool isImportingDocx;
  final bool isDownloadingTemplate;
  final VoidCallback onPickOpenAt;
  final VoidCallback? onClearOpenAt;
  final VoidCallback onPickCloseAt;
  final VoidCallback? onClearCloseAt;
  final ValueChanged<int> onSelectPresetDuration;
  final ValueChanged<bool> onToggleShuffle;
  final ValueChanged<String> onQuestionCountsChanged;
  final VoidCallback onSaveSchedule;
  final VoidCallback onImportDocx;
  final VoidCallback onAppendDocx;
  final VoidCallback onDownloadTemplate;

  @override
  State<LecturerExamSessionTab> createState() => _LecturerExamSessionTabState();
}

class _LecturerExamSessionTabState extends State<LecturerExamSessionTab> {
  static const _presetMinutes = [15, 30, 45, 60, 90];

  bool _isConfigSectionExpanded = false;
  bool _isQuestionListExpanded = false;
  bool _isReimportExpanded = false;

  Future<void> _confirmReimportDocx(int currentQuestionCount) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        icon: const Icon(
          Icons.warning_amber_rounded,
          color: Color(0xFFDC2626),
          size: 32,
        ),
        title: const Text(
          'Cảnh báo nhập lại đề trắc nghiệm',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Text(
          'Thao tác Nhập lại đề trắc nghiệm từ file Word sẽ xoá toàn bộ $currentQuestionCount câu hỏi hiện có trong ngân hàng của kíp thi này và thay thế bằng danh sách câu hỏi từ file Word mới.\n\nBạn có chắc chắn muốn tiếp tục không?',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Xác nhận nhập lại'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _isReimportExpanded = false);
      widget.onImportDocx();
    }
  }

  ({String label, Color bg, Color fg}) _scheduleStatusBadge() {
    final now = DateTime.now();
    if (widget.openAtDraft == null || widget.closeAtDraft == null) {
      return (
        label: 'Chưa mở lịch',
        bg: const Color(0xFFF3F4F6),
        fg: MethusSubpageAppBar.textMuted,
      );
    }
    if (now.isBefore(widget.openAtDraft!)) {
      return (
        label: 'Sắp mở',
        bg: const Color(0xFFFEF3C7),
        fg: const Color(0xFFB45309),
      );
    }
    if (now.isAfter(widget.closeAtDraft!)) {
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
    final questions = widget.examConfig.questions;
    final tfPool = questions.where((q) => q.isTrueFalse).length;
    final scPool = questions.length - tfPool;
    final parsedDraftDuration = int.tryParse(
      widget.durationController.text.trim(),
    );
    final hasUnsavedSchedule =
        widget.openAtDraft != widget.examConfig.openAt ||
        widget.closeAtDraft != widget.examConfig.closeAt ||
        parsedDraftDuration != widget.examConfig.durationMinutes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
      children: [
        // ==================== MỤC 1: CẤU HÌNH ĐỀ THI ====================
        _CollapsibleSectionHeading(
          key: const ValueKey('sectionExamConfigToggle'),
          icon: Icons.tune_rounded,
          title: 'Cấu hình đề thi',
          isExpanded: _isConfigSectionExpanded,
          onTap: () => setState(
            () => _isConfigSectionExpanded = !_isConfigSectionExpanded,
          ),
        ),
        if (_isConfigSectionExpanded) ...[
          const SizedBox(height: 10),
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
                // 1. Cấu hình thời gian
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
                        'Cấu hình thời gian',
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
                  valueText: widget.openAtDraft == null
                      ? 'Chọn ngày & giờ mở kíp thi'
                      : formatDateTimeVi(widget.openAtDraft),
                  hasValue: widget.openAtDraft != null,
                  onTap: widget.onPickOpenAt,
                  onClear: widget.onClearOpenAt,
                ),
                const SizedBox(height: 10),
                _DateTimeFieldTile(
                  prefixLabel: 'Đến',
                  valueText: widget.closeAtDraft == null
                      ? 'Chọn ngày & giờ đóng kíp thi'
                      : formatDateTimeVi(widget.closeAtDraft),
                  hasValue: widget.closeAtDraft != null,
                  onTap: widget.onPickCloseAt,
                  onClear: widget.onClearCloseAt,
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
                  controller: widget.durationController,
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
                        onSelected: (_) => widget.onSelectPresetDuration(mins),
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

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(
                    height: 1,
                    color: MethusSubpageAppBar.cardBorder,
                  ),
                ),

                // 2. Tải câu hỏi
                Row(
                  children: [
                    const Icon(
                      Icons.upload_file_rounded,
                      color: MethusSubpageAppBar.forestGreen,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tải câu hỏi',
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
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: questions.isEmpty
                          ? Material(
                              color: const Color(0xFFEDF6ED),
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: widget.isImportingDocx
                                    ? null
                                    : widget.onImportDocx,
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
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        alignment: Alignment.center,
                                        child: widget.isImportingDocx
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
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
                                              'Nhập đề trắc nghiệm từ file Word',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: MethusSubpageAppBar
                                                    .forestGreen,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                height: 1.25,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              widget.isImportingDocx
                                                  ? 'Đang đọc câu hỏi...'
                                                  : 'Chọn file Word (.docx)',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: MethusSubpageAppBar
                                                    .textMuted,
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
                            )
                          : Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFEDF6ED),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              foregroundDecoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFB7D8BA),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          InkWell(
                                            key: const ValueKey(
                                              'appendDocxButton',
                                            ),
                                            onTap: widget.isImportingDocx
                                                ? null
                                                : widget.onAppendDocx,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 12,
                                                  ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 38,
                                                    height: 38,
                                                    decoration: BoxDecoration(
                                                      color: MethusSubpageAppBar
                                                          .forestGreen,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                    alignment: Alignment.center,
                                                    child: widget.isImportingDocx
                                                        ? const SizedBox(
                                                            width: 18,
                                                            height: 18,
                                                            child:
                                                                CircularProgressIndicator(
                                                                  strokeWidth:
                                                                      2,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                          )
                                                        : const Icon(
                                                            Icons
                                                                .playlist_add_rounded,
                                                            color: Colors.white,
                                                            size: 20,
                                                          ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        const Text(
                                                          'Thêm câu hỏi từ file Word',
                                                          maxLines: 2,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            color:
                                                                MethusSubpageAppBar
                                                                    .forestGreen,
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            height: 1.25,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 3,
                                                        ),
                                                        Text(
                                                          widget.isImportingDocx
                                                              ? 'Đang đọc câu hỏi...'
                                                              : (widget.examConfig
                                                                            .sourceFileName !=
                                                                        null
                                                                    ? 'Đã tải: ${widget.examConfig.sourceFileName}'
                                                                    : 'Chọn file Word (.docx)'),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                                color:
                                                                    MethusSubpageAppBar
                                                                        .textMuted,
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
                                          if (_isReimportExpanded) ...[
                                            const Divider(
                                              height: 1,
                                              color: Color(0xFFB7D8BA),
                                            ),
                                            InkWell(
                                              key: const ValueKey(
                                                'reimportDocxOptionButton',
                                              ),
                                              onTap: widget.isImportingDocx
                                                  ? null
                                                  : () => _confirmReimportDocx(
                                                      questions.length,
                                                    ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 12,
                                                    ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 38,
                                                      height: 38,
                                                      decoration: BoxDecoration(
                                                        color: const Color(
                                                          0xFFB91C1C,
                                                        ).withValues(
                                                          alpha: 0.12,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              10,
                                                            ),
                                                      ),
                                                      alignment:
                                                          Alignment.center,
                                                      child: const Icon(
                                                        Icons
                                                            .restart_alt_rounded,
                                                        color: Color(
                                                          0xFFB91C1C,
                                                        ),
                                                        size: 20,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    const Expanded(
                                                      child: Column(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            'Nhập lại đề trắc nghiệm từ file Word',
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              color: Color(
                                                                0xFFB91C1C,
                                                              ),
                                                              fontSize: 13.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              height: 1.25,
                                                            ),
                                                          ),
                                                          SizedBox(height: 3),
                                                          Text(
                                                            'Xoá bộ câu hỏi hiện tại và tải file mới',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              color:
                                                                  MethusSubpageAppBar
                                                                      .textMuted,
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
                                          ],
                                        ],
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      color: const Color(0xFFB7D8BA),
                                    ),
                                    InkWell(
                                      key: const ValueKey(
                                        'toggleReimportOptionsButton',
                                      ),
                                      onTap: widget.isImportingDocx
                                          ? null
                                          : () => setState(
                                              () => _isReimportExpanded =
                                                  !_isReimportExpanded,
                                            ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Center(
                                          child: Icon(
                                            _isReimportExpanded
                                                ? Icons
                                                      .keyboard_arrow_up_rounded
                                                : Icons
                                                      .keyboard_arrow_down_rounded,
                                            color:
                                                MethusSubpageAppBar.forestGreen,
                                            size: 22,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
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
                        onTap: widget.isDownloadingTemplate
                            ? null
                            : widget.onDownloadTemplate,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 96,
                            minHeight: 64,
                          ),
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
                              if (widget.isDownloadingTemplate)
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

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(
                    height: 1,
                    color: MethusSubpageAppBar.cardBorder,
                  ),
                ),

                // 3. Phân bổ câu hỏi & Đảo câu hỏi + Nút lưu chung
                _buildExamDistributionCardBody(
                  questions,
                  scPool,
                  tfPool,
                  hasUnsavedSchedule: hasUnsavedSchedule,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),

        // ==================== MỤC 2: DANH SÁCH CÂU HỎI ====================
        _CollapsibleSectionHeading(
          key: const ValueKey('sectionQuestionListToggle'),
          icon: Icons.format_list_numbered_rounded,
          title: 'Danh sách câu hỏi',
          badgeText: '${questions.length}',
          isExpanded: _isQuestionListExpanded,
          onTap: () => setState(
            () => _isQuestionListExpanded = !_isQuestionListExpanded,
          ),
        ),
        if (_isQuestionListExpanded) ...[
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
                'Chưa có câu hỏi nào được tải lên.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: MethusSubpageAppBar.textMuted,
                  height: 1.45,
                ),
              ),
            )
          else
            for (var i = 0; i < questions.length; i++)
              _buildQuestionPreviewCard(questions[i], i + 1),
        ],
      ],
    );
  }

  Widget _buildExamDistributionCardBody(
    List<ExamQuestion> questions,
    int scPool,
    int tfPool, {
    required bool hasUnsavedSchedule,
  }) {
    final totalPool = questions.length;
    final rawScText = widget.singleChoiceCountController.text.trim();
    final rawTfText = widget.trueFalseCountController.text.trim();
    final hasFilledCounts = rawScText.isNotEmpty && rawTfText.isNotEmpty;

    final draftSc = rawScText.isEmpty
        ? 0
        : (int.tryParse(rawScText) ?? 0).clamp(0, scPool);
    final draftTf = rawTfText.isEmpty
        ? 0
        : (int.tryParse(rawTfText) ?? 0).clamp(0, tfPool);
    final draftTotal = draftSc + draftTf;

    final savedDist = widget.examConfig.effectiveDistribution;
    final hasSavedExplicit =
        widget.examConfig.questionsPerExam != null ||
        widget.examConfig.trueFalseCount != null;
    final hasUnsavedAny =
        hasUnsavedSchedule ||
        widget.shuffleQuestionsDraft != widget.examConfig.shuffleQuestions ||
        (hasFilledCounts &&
            (draftSc != savedDist.singleChoice ||
                draftTf != savedDist.trueFalse)) ||
        (!hasFilledCounts && hasSavedExplicit);

    final scorePerQuestion = hasFilledCounts && draftTotal >= 1
        ? (widget.maxScore / draftTotal).toStringAsFixed(2)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Icon(
              Icons.settings,
              color: MethusSubpageAppBar.forestGreen,
              size: 20,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Cấu hình đề thi',
                style: TextStyle(
                  color: MethusSubpageAppBar.textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Material(
          color: const Color(0xFFF9FAFB),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: MethusSubpageAppBar.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile.adaptive(
            key: const ValueKey('shuffleQuestionsSwitch'),
            value: widget.shuffleQuestionsDraft,
            onChanged: widget.onToggleShuffle,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            dense: true,
            activeTrackColor: MethusSubpageAppBar.forestGreen,
            title: const Text(
              'Đảo câu hỏi cho mỗi thí sinh',
              style: TextStyle(
                color: MethusSubpageAppBar.textPrimary,
                fontSize: 14.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          totalPool > 0 ? 'Số câu hỏi trắc nghiệm *' : 'Số câu hỏi trắc nghiệm',
          style: const TextStyle(
            color: MethusSubpageAppBar.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('singleChoiceCountField'),
          controller: widget.singleChoiceCountController,
          onChanged: widget.onQuestionCountsChanged,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: 'Bắt buộc nhập (VD: 10)',
            helperText: totalPool > 0 ? 'Ngân hàng hiện có: $scPool câu' : null,
            prefixIcon: const Icon(Icons.radio_button_checked_rounded, size: 19),
            suffixText: 'câu',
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
        const SizedBox(height: 12),
        Text(
          totalPool > 0 ? 'Số câu Đúng/Sai *' : 'Số câu Đúng/Sai',
          style: const TextStyle(
            color: MethusSubpageAppBar.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('trueFalseCountField'),
          controller: widget.trueFalseCountController,
          onChanged: widget.onQuestionCountsChanged,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: 'Bắt buộc nhập (VD: 0)',
            helperText: totalPool > 0 ? 'Ngân hàng hiện có: $tfPool câu' : null,
            prefixIcon: const Icon(Icons.rule_rounded, size: 19),
            suffixText: 'câu',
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
        if (totalPool > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: hasFilledCounts && draftTotal >= 1
                  ? const Color(0xFFEDF6ED)
                  : const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasFilledCounts && draftTotal >= 1
                    ? const Color(0xFFB7D8BA)
                    : const Color(0xFFFDE68A),
              ),
            ),
            child: hasFilledCounts && draftTotal >= 1
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cơ cấu 1 đề: $draftTotal câu ($draftSc Trắc nghiệm • $draftTf Đúng / Sai)',
                        style: const TextStyle(
                          color: MethusSubpageAppBar.forestGreen,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (scorePerQuestion != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Điểm chia đều: $scorePerQuestion điểm/câu (Đúng / Sai chỉ được điểm khi đúng hết).',
                          style: const TextStyle(
                            color: MethusSubpageAppBar.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  )
                : const Text(
                    'Vui lòng nhập đầy đủ số câu hỏi trắc nghiệm và số câu Đúng/Sai (tổng số câu mỗi kíp thi phải ≥ 1).',
                    style: TextStyle(
                      color: Color(0xFF92400E),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          height: 44,
          child: FilledButton.icon(
            key: const ValueKey('saveExamConfigButton'),
            onPressed: widget.isSavingSchedule ? null : widget.onSaveSchedule,
            style: FilledButton.styleFrom(
              backgroundColor: MethusSubpageAppBar.forestGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: widget.isSavingSchedule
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
              hasUnsavedAny
                  ? 'Lưu cấu hình đề thi *'
                  : 'Lưu cấu hình đề thi',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionPreviewCard(ExamQuestion q, int displayNumber) {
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
                child: LatexText(
                  q.question,
                  prefixSpan: TextSpan(
                    text: 'Câu $displayNumber. ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: MethusSubpageAppBar.forestGreen,
                    ),
                  ),
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                    color: MethusSubpageAppBar.textPrimary,
                  ),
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
                    child: LatexText(
                      opt.text,
                      style: TextStyle(
                        color: MethusSubpageAppBar.textPrimary,
                        fontSize: 13.5,
                        height: 1.4,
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
                      Icons.check_circle,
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

/// Tiêu đề mục lớn có mũi tên `>` ngay bên cạnh để mở rộng / thu gọn.
class _CollapsibleSectionHeading extends StatelessWidget {
  const _CollapsibleSectionHeading({
    super.key,
    required this.icon,
    required this.title,
    required this.isExpanded,
    required this.onTap,
    this.badgeText,
  });

  final IconData icon;
  final String title;
  final bool isExpanded;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: [
            Icon(icon, size: 19, color: MethusSubpageAppBar.forestGreen),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                title,
                style: const TextStyle(
                  color: MethusSubpageAppBar.forestGreen,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 4),
            AnimatedRotation(
              turns: isExpanded ? 0.25 : 0.0,
              duration: const Duration(milliseconds: 180),
              child: const Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: MethusSubpageAppBar.forestGreen,
              ),
            ),
            if (badgeText != null) ...[
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF6ED),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badgeText câu',
                  style: const TextStyle(
                    color: MethusSubpageAppBar.forestGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: MethusSubpageAppBar.cardBorder),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 44,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
                IconButton(
                  onPressed: onClear,
                  icon: const Icon(Icons.close, size: 17),
                  tooltip: 'Xoá',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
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
