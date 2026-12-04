import 'dart:async';

import 'package:demo_app/screen/auth_error_screen.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:flutter/material.dart';

enum _OcrOutcome { clear, unclearSymbols, uploadFailed }

class _TopicContent {
  const _TopicContent({
    required this.topic,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.rawOcrUnclear,
    required this.expectedFormula,
    required this.vivaQuestion,
    required this.vivaKeywords,
    required this.detailedSolution,
  });

  final String topic;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String rawOcrUnclear;
  final String expectedFormula;
  final String vivaQuestion;
  final List<String> vivaKeywords;
  final String detailedSolution;
}

const Map<String, _TopicContent> _calculus1Topics = {
  'Giới hạn': _TopicContent(
    topic: 'Giới hạn',
    prompt: 'Tính giới hạn: lim(x→0) (sin(3x) - 3x) / x³',
    options: ['0', '-9/2', '9/2', '-3/2'],
    correctIndex: 1,
    rawOcrUnclear: 'lim(x->0) (sin(3x) - 3x) / x?  [ký hiệu mũ chưa rõ]',
    expectedFormula: 'lim(x→0) (sin(3x) - 3x) / x³ = -9/2',
    vivaQuestion:
        'Vì sao không thể thay trực tiếp sin(3x) ~ 3x ở tử số trong giới hạn này?',
    vivaKeywords: ['hiệu', 'triệt tiêu', 'taylor', 'l’hôpital', 'lopital', 'bậc'],
    detailedSolution:
        'Khai triển Taylor đến bậc 3: sin(3x) = 3x - (3x)³/6 + o(x³) = 3x - (9/2)x³ + o(x³). '
        'Suy ra (sin(3x) - 3x) / x³ = -9/2 + o(1) → -9/2 khi x → 0.',
  ),
  'Đạo hàm': _TopicContent(
    topic: 'Đạo hàm',
    prompt: 'Tính đạo hàm cấp 1 của hàm số f(x) = √(x² + 1) tại x = √3',
    options: ['√3 / 2', '1 / 2', '2 / √3', '√3'],
    correctIndex: 0,
    rawOcrUnclear: "f'(x) = ? / (2 * ?(x^2 + 1))  [ký hiệu √ chưa rõ]",
    expectedFormula: "f'(x) = x / √(x² + 1) ⇒ f'(√3) = √3 / 2",
    vivaQuestion:
        'Khi đạo hàm hàm hợp √(u(x)), bạn đã áp dụng quy tắc nào và vì sao cần nhân thêm u\'(x)?',
    vivaKeywords: ['hàm hợp', 'chain', 'nhân', '2x', 'u\'', 'đạo hàm'],
    detailedSolution:
        'Áp dụng quy tắc đạo hàm hàm hợp (√u)\' = u\' / (2√u) với u = x² + 1, u\' = 2x. '
        'Do đó f\'(x) = 2x / (2√(x² + 1)) = x / √(x² + 1). Tại x = √3: f\'(√3) = √3 / 2.',
  ),
  'Tích phân': _TopicContent(
    topic: 'Tích phân',
    prompt: 'Tính tích phân xác định: I = ∫[0 → 1] x · e^(x²) dx',
    options: ['(e - 1) / 2', 'e - 1', 'e / 2', '2(e - 1)'],
    correctIndex: 0,
    rawOcrUnclear: 'I = ?[0->1] x * e^(x?) dx  [ký hiệu ∫ và mũ chưa rõ]',
    expectedFormula: 'I = ∫[0→1] x·e^(x²) dx = (1/2)∫[0→1] e^u du = (e - 1)/2',
    vivaQuestion:
        'Phép đổi biến u = x² làm thay đổi vi phân dx và cận tích phân [0, 1] như thế nào?',
    vivaKeywords: ['du', '2x', '1/2', 'cận', 'đổi biến', '0', '1'],
    detailedSolution:
        'Đặt u = x² ⇒ du = 2x dx ⇒ x dx = (1/2) du. '
        'Đổi cận: x = 0 ⇒ u = 0; x = 1 ⇒ u = 1. '
        'Suy ra I = (1/2) ∫[0→1] e^u du = (1/2)(e¹ - e⁰) = (e - 1)/2.',
  ),
};

/// Chuỗi luồng Giải tích 1 (F02) đầy đủ 6 bước + rẽ nhánh ngoại lệ theo sơ đồ:
/// - Bước 1: Kiểm tra phiên SV (hết phiên/sai quyền -> Lỗi Đỏ -> /dang-nhap)
/// - Bước 2: Chọn đề Giải tích 1 (Giới hạn / Đạo hàm / Tích phân) & Chế độ
/// - Bước 3: Làm bài / Tải ảnh bài làm (OCR + Lỗi tải ảnh Đỏ + Cảnh báo Cam/Vàng)
/// - Bước 4: Xác nhận & Sửa bản gõ nhận diện (Bắt buộc xác nhận mới mở khóa Bước 5)
/// - Bước 5: Vấn đáp (Follow-up question đánh giá độ hiểu bản chất)
/// - Bước 6: Xem Kết quả & Hậu xử lý đồng bộ (/sv, /sv/cau-sai, /gv/lop)
class StudentPracticeFlowScreen extends StatefulWidget {
  const StudentPracticeFlowScreen({
    super.key,
    required this.studentProfile,
    this.initialTopic = 'Giới hạn',
    this.initialFocusMode = false,
    this.onOpenWrongQuestions,
  });

  final UserProfile studentProfile;
  final String initialTopic;
  final bool initialFocusMode;
  final VoidCallback? onOpenWrongQuestions;

  @override
  State<StudentPracticeFlowScreen> createState() =>
      _StudentPracticeFlowScreenState();
}

class _StudentPracticeFlowScreenState extends State<StudentPracticeFlowScreen> {
  static const _greenPrimary = Color(0xFF16A34A);
  static const _amberWarning = Color(0xFFD97706);
  static const _redError = Color(0xFFDC2626);

  /// Bước hiện tại: 2..6 (Bước 1 xác thực chạy tự động khi mở luồng).
  int _step = 2;
  late String _selectedTopic;
  late bool _focusMode;

  int? _selectedOption;
  bool _usePhotoSubmission = true;
  _OcrOutcome? _ocrOutcome;
  String? _uploadErrorReason;
  bool _ocrConfirmed = false;
  late TextEditingController _ocrEditorCtrl;
  final _vivaAnswerCtrl = TextEditingController();

  double _finalScore = 0;
  int _understandingPercent = 0;
  bool _syncedAfterStep6 = false;

  _TopicContent get _topic =>
      _calculus1Topics[_selectedTopic] ?? _calculus1Topics['Giới hạn']!;

  @override
  void initState() {
    super.initState();
    _selectedTopic = _calculus1Topics.containsKey(widget.initialTopic)
        ? widget.initialTopic
        : 'Giới hạn';
    _focusMode = widget.initialFocusMode;
    _ocrEditorCtrl = TextEditingController(text: _topic.expectedFormula);
  }

  @override
  void dispose() {
    _ocrEditorCtrl.dispose();
    _vivaAnswerCtrl.dispose();
    super.dispose();
  }

  bool get _hasActiveStudentAccess => widget.studentProfile.isStudent;

  void _triggerAuthError({required String message}) {
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => AuthErrorScreen(
            title: 'Lỗi Xác thực / Sai quyền (F02)',
            message: message,
            details: 'Luồng luyện thi yêu cầu phiên Sinh viên hợp lệ.',
          ),
        ),
      ),
    );
  }

  void _selectTopic(String topic) {
    setState(() {
      _selectedTopic = topic;
      _selectedOption = null;
      _ocrOutcome = null;
      _uploadErrorReason = null;
      _ocrConfirmed = false;
      _ocrEditorCtrl.text = _topic.expectedFormula;
    });
  }

  void _simulateImageUpload(_OcrOutcome outcome, {String? errorDetail}) {
    setState(() {
      _ocrOutcome = outcome;
      if (outcome == _OcrOutcome.uploadFailed) {
        _uploadErrorReason =
            errorDetail ??
            'Mất kết nối mạng hoặc ảnh bài làm sai định dạng / bị mờ quá mức.';
        _ocrConfirmed = false;
      } else if (outcome == _OcrOutcome.unclearSymbols) {
        _uploadErrorReason = null;
        _ocrConfirmed = false;
        _ocrEditorCtrl.text = _topic.rawOcrUnclear;
      } else {
        _uploadErrorReason = null;
        _ocrConfirmed = true;
        _ocrEditorCtrl.text = _topic.expectedFormula;
      }
    });
  }

  void _finishVivaAndScore() {
    final answerCorrect = _selectedOption == _topic.correctIndex;
    final vivaText = _vivaAnswerCtrl.text.trim().toLowerCase();
    final matchedKeywords = _topic.vivaKeywords
        .where((kw) => vivaText.contains(kw.toLowerCase()))
        .length;

    final vivaScoreRatio = vivaText.isEmpty
        ? 0.25
        : ((0.45 + matchedKeywords * 0.22).clamp(0.45, 1.0));
    final understanding = (vivaScoreRatio * 100).round();

    double score = 0;
    if (!_usePhotoSubmission) {
      score = (answerCorrect ? 6.5 : 2.5) + vivaScoreRatio * 3.5;
    } else {
      final hasCleanFormula =
          _ocrConfirmed && !_ocrEditorCtrl.text.contains('?');
      score =
          (answerCorrect ? 4.0 : 1.5) +
          (hasCleanFormula ? 2.5 : 1.0) +
          vivaScoreRatio * 3.5;
    }
    score = double.parse(score.clamp(0.0, 10.0).toStringAsFixed(1));

    WrongQuestionItem? wrongItem;
    if (!answerCorrect || score < 8.5) {
      wrongItem = WrongQuestionItem(
        id: 'wq-${DateTime.now().millisecondsSinceEpoch}',
        subject: 'Giải tích 1',
        topic: _topic.topic,
        prompt: _topic.prompt,
        studentAnswer: _selectedOption != null
            ? 'Chọn: ${_topic.options[_selectedOption!]} | Bài gõ: ${_ocrEditorCtrl.text.trim()}'
            : 'Bài gõ OCR: ${_ocrEditorCtrl.text.trim()}',
        correctSolution: _topic.detailedSolution,
        understandingPercent: understanding,
        recordedAt: DateTime.now(),
      );
    }

    LearningHubStore.instance.recordPracticeResult(
      subject: 'Giải tích 1',
      topic: _topic.topic,
      scoreOutOfTen: score,
      understandingPercent: understanding,
      wrongItem: wrongItem,
    );

    setState(() {
      _finalScore = score;
      _understandingPercent = understanding;
      _syncedAfterStep6 = true;
      _step = 6;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasActiveStudentAccess) {
      return const AuthErrorScreen(
        title: 'Lỗi Xác thực / Sai quyền',
        message: 'Chỉ tài khoản Sinh viên mới có quyền vào luồng luyện thi F02.',
      );
    }

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Luyện thi Giải tích 1 (F02)'),
        actions: [
          Chip(
            label: Text(_focusMode ? 'Tập trung' : 'Thường'),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          _buildStepperHeader(theme),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: switch (_step) {
                    2 => _buildStep2ChooseExam(theme),
                    3 => _buildStep3DoExamAndOcr(theme),
                    4 => _buildStep4ConfirmOcr(theme),
                    5 => _buildStep5Viva(theme),
                    _ => _buildStep6Results(theme),
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepperHeader(ThemeData theme) {
    const labels = [
      '1. Xác thực',
      '2. Chọn đề',
      '3. Làm bài/OCR',
      '4. Sửa bản gõ',
      '5. Vấn đáp',
      '6. Kết quả',
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: List.generate(labels.length, (idx) {
          final stepNumber = idx + 1;
          final isCurrent = _step == stepNumber;
          final isDone = stepNumber < _step || stepNumber == 1;
          final isWarningStep =
              stepNumber == 4 &&
              _ocrOutcome == _OcrOutcome.unclearSymbols &&
              !_ocrConfirmed;

          final color = isWarningStep
              ? _amberWarning
              : isCurrent || isDone
              ? _greenPrimary
              : theme.colorScheme.outline;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isCurrent
                    ? color.withValues(alpha: 0.14)
                    : isDone
                    ? color.withValues(alpha: 0.08)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isWarningStep
                        ? Icons.warning_amber_rounded
                        : isDone && !isCurrent
                        ? Icons.check_circle
                        : Icons.radio_button_checked,
                    size: 15,
                    color: color,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    labels[idx],
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: color,
                      fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStep2ChooseExam(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: const Color(0xFFF0FDF4),
          child: ListTile(
            leading: const Icon(Icons.verified_user, color: _greenPrimary),
            title: const Text('Bước 1: Đã xác thực phiên Sinh viên'),
            subtitle: Text(
              '${widget.studentProfile.fullName} • MSSV: ${widget.studentProfile.studentCodeText}',
            ),
            trailing: TextButton(
              onPressed: () => _triggerAuthError(
                message: 'Phiên đăng nhập mô phỏng hết hạn tại Bước 1.',
              ),
              child: const Text('Test hết phiên'),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Bước 2: Chọn đề (Giải tích 1)',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text('Chọn chuyên đề trọng tâm và chế độ luyện thi:'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _calculus1Topics.keys.map((topicName) {
            final selected = _selectedTopic == topicName;
            return ChoiceChip(
              label: Text(topicName),
              selected: selected,
              onSelected: (_) => _selectTopic(topicName),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chế độ làm bài',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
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
                  onSelectionChanged: (v) =>
                      setState(() => _focusMode = v.first),
                ),
                const SizedBox(height: 12),
                Text(
                  'Đề đã chọn: Giải tích 1 - $_selectedTopic',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(_topic.prompt),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _greenPrimary),
          onPressed: () => setState(() => _step = 3),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Bắt đầu Bước 3: Làm bài & Tải ảnh OCR'),
        ),
      ],
    );
  }

  Widget _buildStep3DoExamAndOcr(ThemeData theme) {
    final isUploadError = _ocrOutcome == _OcrOutcome.uploadFailed;
    final isUnclearWarning =
        _ocrOutcome == _OcrOutcome.unclearSymbols && !_ocrConfirmed;
    final canSkipToViva =
        !_usePhotoSubmission || (_ocrOutcome == _OcrOutcome.clear && _ocrConfirmed);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Bước 3: Làm bài / Tải ảnh bài làm',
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
                Chip(label: Text('Giải tích 1 • ${_topic.topic}')),
                const SizedBox(height: 8),
                Text(
                  _topic.prompt,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Chọn đáp án kết quả cuối:'),
                const SizedBox(height: 8),
                ...List.generate(_topic.options.length, (i) {
                  final selected = _selectedOption == i;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        backgroundColor: selected
                            ? const Color(0xFFDCFCE7)
                            : null,
                      ),
                      onPressed: () => setState(() => _selectedOption = i),
                      child: Text(
                        '${String.fromCharCode(65 + i)}. ${_topic.options[i]}',
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        SwitchListTile(
          value: _usePhotoSubmission,
          onChanged: (v) => setState(() => _usePhotoSubmission = v),
          title: const Text('Tải ảnh bài giải tự luận để chạy OCR ký hiệu toán'),
          subtitle: const Text('Hệ thống tự nhận diện ∫, lim, √, lũy thừa'),
        ),
        if (_usePhotoSubmission) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tải ảnh bài làm & Chạy OCR',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            _simulateImageUpload(_OcrOutcome.clear),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Tải ảnh rõ (OCR chuẩn)'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _simulateImageUpload(_OcrOutcome.unclearSymbols),
                        icon: const Icon(
                          Icons.warning_amber_rounded,
                          color: _amberWarning,
                        ),
                        label: const Text('Ảnh ký hiệu mờ (Cần sửa OCR)'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _simulateImageUpload(
                          _OcrOutcome.uploadFailed,
                          errorDetail:
                              'Mất kết nối mạng hoặc ảnh quá dung lượng / sai định dạng.',
                        ),
                        icon: const Icon(
                          Icons.cloud_off_rounded,
                          color: _redError,
                        ),
                        label: const Text('Mô phỏng lỗi tải ảnh'),
                      ),
                    ],
                  ),
                  if (_ocrOutcome == _OcrOutcome.clear) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _greenPrimary),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle, color: _greenPrimary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'OCR rõ nét: ${_ocrEditorCtrl.text}\nBạn có thể chuyển thẳng sang Bước 5 (Vấn đáp).',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (isUploadError) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _redError),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.error_outline, color: _redError),
                              SizedBox(width: 8),
                              Text(
                                'LỖI TẢI ẢNH THẤT BẠI',
                                style: TextStyle(
                                  color: _redError,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(_uploadErrorReason ?? ''),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _redError,
                            ),
                            onPressed: () => setState(() {
                              _ocrOutcome = null;
                              _uploadErrorReason = null;
                            }),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Tải lại ảnh'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (isUnclearWarning) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _amberWarning),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: _amberWarning,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'CẢNH BÁO: Cần sửa bản đọc (OCR)',
                                  style: TextStyle(
                                    color: _amberWarning,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Nhận diện ∫, lim, √, mũ chưa chắc chắn: "${_ocrEditorCtrl.text}".\n'
                            'Nút chuyển sang bước Vấn đáp đã bị khóa — bắt buộc sửa thủ công và xác nhận ở Bước 4.',
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _amberWarning,
                            ),
                            onPressed: () => setState(() => _step = 4),
                            icon: const Icon(Icons.edit_note_rounded),
                            label: const Text(
                              'Chuyển sang Bước 4: Sửa bản gõ (Bắt buộc)',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            OutlinedButton(
              onPressed: () => setState(() => _step = 2),
              child: const Text('Quay lại'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _greenPrimary),
                onPressed: canSkipToViva
                    ? () => setState(() => _step = 5)
                    : null,
                icon: Icon(
                  canSkipToViva ? Icons.arrow_forward : Icons.lock_outline,
                ),
                label: Text(
                  canSkipToViva
                      ? 'Sang Bước 5: Vấn đáp'
                      : 'Khóa Vấn đáp (Cần ảnh rõ / Xác nhận OCR)',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep4ConfirmOcr(ThemeData theme) {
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
                  controller: _ocrEditorCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Bản gõ công thức toán',
                    hintText: 'Nhập lại chính xác ∫, lim, √, số mũ...',
                  ),
                  onChanged: (_) {
                    if (_ocrConfirmed) {
                      setState(() => _ocrConfirmed = false);
                    }
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ['∫', 'lim(x→0)', '√', 'x³', 'e^(x²)'].map((sym) {
                    return ActionChip(
                      label: Text(sym),
                      onPressed: () {
                        _ocrEditorCtrl.text = '${_ocrEditorCtrl.text} $sym';
                        setState(() => _ocrConfirmed = false);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _ocrEditorCtrl.text = _topic.expectedFormula;
                          _ocrConfirmed = false;
                        });
                      },
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Điền công thức chuẩn gợi ý'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _ocrConfirmed,
                  onChanged: (v) => setState(() => _ocrConfirmed = v ?? false),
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
              onPressed: () => setState(() => _step = 3),
              child: const Text('Về Bước 3'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _greenPrimary),
                onPressed: _ocrConfirmed && _ocrEditorCtrl.text.trim().isNotEmpty
                    ? () => setState(() => _step = 5)
                    : null,
                icon: Icon(
                  _ocrConfirmed ? Icons.lock_open_rounded : Icons.lock_outline,
                ),
                label: const Text('Xác nhận & Mở khóa Bước 5 (Vấn đáp)'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep5Viva(ThemeData theme) {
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
                  _topic.vivaQuestion,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _vivaAnswerCtrl,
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
              onPressed: () => setState(() => _step = 3),
              child: const Text('Quay lại'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _greenPrimary),
                onPressed: _finishVivaAndScore,
                icon: const Icon(Icons.done_all_rounded),
                label: const Text('Nộp vấn đáp & Xem Kết quả (Bước 6)'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep6Results(ThemeData theme) {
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
                      value: '$_finalScore / 10',
                      color: _greenPrimary,
                    ),
                    _MetricBox(
                      label: 'Hiểu bản chất',
                      value: '$_understandingPercent%',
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
                Text(_topic.detailedSolution),
              ],
            ),
          ),
        ),
        if (_syncedAfterStep6) ...[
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
              onPressed: () {
                setState(() {
                  _step = 2;
                  _selectedOption = null;
                  _ocrOutcome = null;
                  _ocrConfirmed = false;
                  _vivaAnswerCtrl.clear();
                  _syncedAfterStep6 = false;
                });
              },
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Chọn đề khác'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onOpenWrongQuestions?.call();
              },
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
