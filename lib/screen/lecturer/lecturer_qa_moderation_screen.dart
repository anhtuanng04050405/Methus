import 'dart:async';

import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình Kiểm duyệt Hỏi đáp cho Giảng viên (`/gv/duyet`):
/// - Duyệt · Gộp · Ẩn · Trả lời câu hỏi của sinh viên (đồng bộ sang `/sv/cau-sai`).
class LecturerQaModerationView extends StatelessWidget {
  const LecturerQaModerationView({super.key});

  Future<void> _openReplyDialog(BuildContext context, QaQuestionItem qa) async {
    final answerCtrl = TextEditingController(text: qa.answer ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Trả lời & Duyệt câu hỏi SV'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              qa.question,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: answerCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Câu trả lời của giảng viên',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Duyệt & Gửi trả lời'),
          ),
        ],
      ),
    );

    final answerText = answerCtrl.text;
    answerCtrl.dispose();

    if (saved != true) return;
    LearningHubStore.instance.moderateQa(
      qa.id,
      status: QaModerationStatus.approved,
      answer: answerText,
    );
    if (context.mounted) {
      showInfoSnackBar(context, 'Đã duyệt và trả lời câu hỏi sinh viên.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = LearningHubStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Duyệt hỏi đáp (/gv/duyet)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Duyệt, gộp câu trùng, ẩn hoặc phản hồi câu hỏi sinh viên.',
            ),
            const SizedBox(height: 12),
            if (store.qaItems.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Chưa có câu hỏi nào từ sinh viên.'),
                ),
              )
            else
              ...store.qaItems.map(
                (qa) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${qa.studentName} • ${qa.subject}',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(switch (qa.status) {
                                  QaModerationStatus.pending => 'Chờ duyệt',
                                  QaModerationStatus.approved => 'Đã duyệt',
                                  QaModerationStatus.merged => 'Đã gộp',
                                  QaModerationStatus.hidden => 'Đã ẩn',
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(qa.question),
                          if (qa.answer != null && qa.answer!.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text('Trả lời: ${qa.answer}'),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () =>
                                    unawaited(_openReplyDialog(context, qa)),
                                icon: const Icon(Icons.reply_rounded, size: 18),
                                label: const Text('Trả lời / Duyệt'),
                              ),
                              OutlinedButton(
                                onPressed: () {
                                  store.moderateQa(
                                    qa.id,
                                    status: QaModerationStatus.merged,
                                  );
                                  showInfoSnackBar(
                                    context,
                                    'Đã đánh dấu gộp câu hỏi.',
                                  );
                                },
                                child: const Text('Gộp'),
                              ),
                              OutlinedButton(
                                onPressed: () {
                                  store.moderateQa(
                                    qa.id,
                                    status: QaModerationStatus.hidden,
                                  );
                                  showInfoSnackBar(
                                    context,
                                    'Đã ẩn câu hỏi khỏi danh sách công khai.',
                                  );
                                },
                                child: const Text('Ẩn'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
