import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:demo_app/utils/ui_feedback.dart';
import 'package:flutter/material.dart';

/// Màn hình bổ trợ của Sinh viên (`/sv/cau-sai`):
/// - Kho câu sai AI đồng bộ từ chuỗi luyện thi Giải tích 1 (F02).
/// - Hỏi đáp gửi câu hỏi cho Giảng viên / Gia sư AI (đồng bộ sang `/gv/duyet`).
class StudentWrongQuestionsView extends StatefulWidget {
  const StudentWrongQuestionsView({
    super.key,
    required this.studentProfile,
    required this.onRetryTopic,
  });

  final UserProfile studentProfile;
  final void Function(String topic) onRetryTopic;

  @override
  State<StudentWrongQuestionsView> createState() =>
      _StudentWrongQuestionsViewState();
}

class _StudentWrongQuestionsViewState extends State<StudentWrongQuestionsView> {
  final _questionCtrl = TextEditingController();
  String _selectedSubject = 'Giải tích 1';

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  void _sendQuestion() {
    final text = _questionCtrl.text.trim();
    if (text.isEmpty) {
      showErrorMessageSnackBar(context, 'Vui lòng nhập nội dung câu hỏi.');
      return;
    }
    LearningHubStore.instance.submitStudentQuestion(
      studentName: widget.studentProfile.fullName,
      subject: _selectedSubject,
      question: text,
    );
    _questionCtrl.clear();
    showInfoSnackBar(
      context,
      'Đã gửi câu hỏi tới mục Duyệt hỏi đáp của Giảng viên.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = LearningHubStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final visibleQa = store.qaItems
            .where((item) => item.status != QaModerationStatus.hidden)
            .toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Kho câu sai AI (/sv/cau-sai)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            if (store.wrongQuestions.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Chưa có câu sai nào. Hoàn thành phiên luyện thi F02 để hệ thống phân tích điểm yếu.',
                  ),
                ),
              )
            else
              ...store.wrongQuestions.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Chip(
                                label: Text('${item.subject} • ${item.topic}'),
                                visualDensity: VisualDensity.compact,
                              ),
                              const Spacer(),
                              Text(
                                'Hiểu bản chất: ${item.understandingPercent}%',
                                style: theme.textTheme.labelSmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.prompt,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Bài làm trước: ${item.studentAnswer}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text('Gợi ý chuẩn: ${item.correctSolution}'),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              FilterChip(
                                selected: item.reviewed,
                                label: Text(
                                  item.reviewed ? 'Đã ôn xong' : 'Đánh dấu đã ôn',
                                ),
                                onSelected: (_) =>
                                    store.toggleWrongQuestionReviewed(item.id),
                              ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: () =>
                                    widget.onRetryTopic(item.topic),
                                icon: const Icon(Icons.replay_rounded),
                                label: const Text('Luyện lại'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Text(
              'Hỏi đáp với Giảng viên / Gia sư AI',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _selectedSubject,
                      decoration: const InputDecoration(labelText: 'Môn học'),
                      items: const [
                        DropdownMenuItem(
                          value: 'Giải tích 1',
                          child: Text('Giải tích 1'),
                        ),
                        DropdownMenuItem(
                          value: 'Giải tích 2',
                          child: Text('Giải tích 2'),
                        ),
                        DropdownMenuItem(
                          value: 'Đại số tuyến tính',
                          child: Text('Đại số tuyến tính'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedSubject = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _questionCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Nhập câu hỏi cần giải đáp',
                        hintText:
                            'VD: Em chưa rõ bước đổi cận trong tích phân xác định...',
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _sendQuestion,
                      icon: const Icon(Icons.send_rounded),
                      label: const Text('Gửi câu hỏi'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ...visibleQa.map(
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
                                QaModerationStatus.approved => 'Đã duyệt',
                                QaModerationStatus.merged => 'Đã gộp',
                                QaModerationStatus.hidden => 'Đã ẩn',
                                QaModerationStatus.pending => 'Chờ duyệt',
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
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('Phản hồi GV: ${qa.answer}'),
                          ),
                        ],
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
