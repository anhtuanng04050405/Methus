import 'package:flutter/material.dart';

/// Bước 4 trong luồng luyện thi F02: Xác nhận & chỉnh sửa bản gõ OCR công thức toán.
class PracticeStep4ConfirmOcr extends StatelessWidget {
  const PracticeStep4ConfirmOcr({
    super.key,
    required this.ocrEditorController,
    required this.ocrConfirmed,
    required this.expectedFormula,
    required this.onFormulaChanged,
    required this.onAppendSymbol,
    required this.onFillExpected,
    required this.onConfirmedChanged,
    required this.onBackToStep3,
    required this.onProceedToStep5,
  });

  static const _greenPrimary = Color(0xFF16A34A);
  static const _amberWarning = Color(0xFFD97706);

  final TextEditingController ocrEditorController;
  final bool ocrConfirmed;
  final String expectedFormula;
  final VoidCallback onFormulaChanged;
  final ValueChanged<String> onAppendSymbol;
  final VoidCallback onFillExpected;
  final ValueChanged<bool> onConfirmedChanged;
  final VoidCallback onBackToStep3;
  final VoidCallback onProceedToStep5;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _amberWarning),
          ),
          child: const Row(
            children: [
              Icon(Icons.fact_check_outlined, color: _amberWarning),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bước 4 - Xác nhận: Đối chiếu ảnh bài làm & sửa công thức toán nhận diện để mở khóa Bước 5 (Vấn đáp).',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Công thức nhận diện (chỉnh sửa thủ công)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: ocrEditorController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Bản gõ công thức toán',
                    hintText: 'Nhập lại chính xác ∫, lim, √, số mũ...',
                  ),
                  onChanged: (_) => onFormulaChanged(),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ['∫', 'lim(x→0)', '√', 'x³', 'e^(x²)'].map((sym) {
                    return ActionChip(
                      label: Text(sym),
                      onPressed: () => onAppendSymbol(sym),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: onFillExpected,
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Điền công thức chuẩn gợi ý'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: ocrConfirmed,
                  onChanged: (v) => onConfirmedChanged(v ?? false),
                  title: const Text(
                    'Tôi đã đối chiếu ảnh bài làm và xác nhận bản gõ công thức là chính xác',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            OutlinedButton(
              onPressed: onBackToStep3,
              child: const Text('Về Bước 3'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _greenPrimary),
                onPressed:
                    ocrConfirmed && ocrEditorController.text.trim().isNotEmpty
                    ? onProceedToStep5
                    : null,
                icon: Icon(
                  ocrConfirmed ? Icons.lock_open_rounded : Icons.lock_outline,
                ),
                label: const Text('Xác nhận & Mở khóa Bước 5 (Vấn đáp)'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Bước 5 trong luồng luyện thi F02: Vấn đáp kiểm tra hiểu bản chất.
class PracticeStep5Viva extends StatelessWidget {
  const PracticeStep5Viva({
    super.key,
    required this.vivaQuestion,
    required this.vivaAnswerController,
    required this.onBackToStep3,
    required this.onFinishViva,
  });

  static const _greenPrimary = Color(0xFF16A34A);

  final String vivaQuestion;
  final TextEditingController vivaAnswerController;
  final VoidCallback onBackToStep3;
  final VoidCallback onFinishViva;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Bước 5: Vấn đáp kiểm tra hiểu bản chất',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Chip(
                  avatar: Icon(Icons.psychology_outlined, size: 18),
                  label: Text('Follow-up Question'),
                ),
                const SizedBox(height: 8),
                Text(
                  vivaQuestion,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: vivaAnswerController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Giải thích bản chất bước giải của bạn',
                    hintText:
                        'Trình bày ngắn gọn điều kiện áp dụng và ý nghĩa bước biến đổi...',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            OutlinedButton(
              onPressed: onBackToStep3,
              child: const Text('Quay lại'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _greenPrimary),
                onPressed: onFinishViva,
                icon: const Icon(Icons.done_all_rounded),
                label: const Text('Nộp vấn đáp & Xem Kết quả (Bước 6)'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Bước 6 trong luồng luyện thi F02: Xem Kết quả & Hậu xử lý đồng bộ.
class PracticeStep6Results extends StatelessWidget {
  const PracticeStep6Results({
    super.key,
    required this.finalScore,
    required this.understandingPercent,
    required this.detailedSolution,
    required this.syncedAfterStep6,
    required this.onChooseAnotherExam,
    required this.onOpenWrongQuestions,
  });

  static const _greenPrimary = Color(0xFF16A34A);

  final double finalScore;
  final int understandingPercent;
  final String detailedSolution;
  final bool syncedAfterStep6;
  final VoidCallback onChooseAnotherExam;
  final VoidCallback onOpenWrongQuestions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: const Color(0xFFF0FDF4),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(
                  Icons.emoji_events_outlined,
                  size: 46,
                  color: _greenPrimary,
                ),
                const SizedBox(height: 8),
                Text(
                  'Bước 6: Kết quả phiên Giải tích 1 (F02)',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _MetricBox(
                      label: 'Điểm số',
                      value: '$finalScore / 10',
                      color: _greenPrimary,
                    ),
                    _MetricBox(
                      label: 'Hiểu bản chất',
                      value: '$understandingPercent%',
                      color: const Color(0xFF1D4ED8),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lời giải chi tiết',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(detailedSolution),
              ],
            ),
          ),
        ),
        if (syncedAfterStep6) ...[
          const SizedBox(height: 14),
          Card(
            color: const Color(0xFFEFF6FF),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.sync_rounded, color: Color(0xFF1D4ED8)),
                      SizedBox(width: 8),
                      Text(
                        'Hậu xử lý đồng bộ hoàn tất',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• Đã cập nhật % nắm vững Giải tích 1 và chuỗi ngày học lên Dashboard (/sv).\n'
                    '• Đã đồng bộ câu cần ôn vào Kho câu sai (/sv/cau-sai) và phân tích lớp (/gv/lop).',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            OutlinedButton.icon(
              onPressed: onChooseAnotherExam,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Chọn đề khác'),
            ),
            FilledButton.icon(
              onPressed: onOpenWrongQuestions,
              icon: const Icon(Icons.auto_stories_outlined),
              label: const Text('Xem Kho câu sai & Hỏi đáp'),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
