import 'dart:convert';
import 'dart:math';

import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/submissions_service.dart';

export 'package:demo_app/utils/interview_models.dart';

/// Trạng thái khung thời gian mở kíp thi.
enum ExamWindowStatus {
  /// Giảng viên chưa cấu hình đủ thời gian mở (`Từ`) và đóng (`Đến`).
  notScheduled,

  /// Hiện tại chưa đến thời điểm mở kíp thi.
  upcoming,

  /// Đang trong khung thời gian mở kíp thi.
  open,

  /// Đã quá thời gian đóng kíp thi.
  closed,
}

/// Loại câu hỏi trong đề thi.
enum ExamQuestionType {
  /// Trắc nghiệm chọn 1 đáp án đúng (A, B, C, D...).
  singleChoice,

  /// Câu hỏi Đúng / Sai gồm một hoặc nhiều ý (A, B, C, D, E...; ý có `*` là Đúng, không có `*` là Sai).
  trueFalse,
}

/// Một phương án lựa chọn (A, B, C, D...) trong câu hỏi trắc nghiệm hoặc một ý Đúng/Sai.
class ExamOption {
  const ExamOption({
    required this.label,
    required this.text,
    this.isCorrect = false,
  });

  final String label;
  final String text;
  final bool isCorrect;

  Map<String, dynamic> toMap() => {
    'label': label,
    'text': text,
    if (isCorrect) 'isCorrect': true,
  };

  factory ExamOption.fromMap(Map<String, dynamic> map) {
    return ExamOption(
      label: map['label']?.toString() ?? '',
      text: map['text']?.toString() ?? '',
      isCorrect: map['isCorrect'] == true,
    );
  }
}

/// Một câu hỏi đọc từ file `.docx` theo mẫu `cauhoi_mau.docx`.
class ExamQuestion {
  const ExamQuestion({
    required this.number,
    required this.question,
    required this.options,
    this.type = ExamQuestionType.singleChoice,
  });

  final int number;
  final String question;
  final List<ExamOption> options;
  final ExamQuestionType type;

  bool get isTrueFalse => type == ExamQuestionType.trueFalse;

  String? get correctLabel {
    for (final opt in options) {
      if (opt.isCorrect) return opt.label;
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
    'number': number,
    'question': question,
    if (isTrueFalse) 'type': ExamQuestionType.trueFalse.name,
    'options': options.map((o) => o.toMap()).toList(),
  };

  factory ExamQuestion.fromMap(Map<String, dynamic> map) {
    final rawOptions = map['options'];
    final options = rawOptions is List
        ? rawOptions
              .whereType<Map>()
              .map((e) => ExamOption.fromMap(Map<String, dynamic>.from(e)))
              .toList()
        : const <ExamOption>[];
    final rawType = map['type']?.toString().trim();
    final inferredType = rawType == ExamQuestionType.trueFalse.name ||
            rawType == 'true_false' ||
            options.where((o) => o.isCorrect).length > 1
        ? ExamQuestionType.trueFalse
        : ExamQuestionType.singleChoice;
    return ExamQuestion(
      number: (map['number'] as num?)?.toInt() ?? 1,
      question: map['question']?.toString() ?? '',
      options: options,
      type: inferredType,
    );
  }
}

/// Kết quả chấm tự động một bài làm trắc nghiệm.
typedef QuizEvaluationResult = ({
  int answeredCount,
  int correctCount,
  int totalQuestions,
  double autoScore,
});

/// Cấu hình kíp thi & đề trắc nghiệm gắn với `AssignmentModel`
/// (lưu JSON trong `assignments.description` để tương thích 100% với Supabase).
class AssignmentExamConfig {
  const AssignmentExamConfig({
    this.note = '',
    this.openAt,
    this.closeAt,
    this.durationMinutes,
    this.sourceFileName,
    this.questions = const [],
    this.shuffleQuestions = false,
    this.questionsPerExam,
    this.trueFalseCount,
  });

  static const int defaultDurationMinutes = 45;

  final String note;
  final DateTime? openAt;
  final DateTime? closeAt;

  /// Thời gian làm bài tính bằng phút do giảng viên giao.
  final int? durationMinutes;
  final String? sourceFileName;
  final List<ExamQuestion> questions;

  /// Có đảo thứ tự câu hỏi cho mỗi lần vào làm bài hay không.
  final bool shuffleQuestions;

  /// Số câu hỏi trong 1 đề thi (`null` hoặc `<= 0` = dùng toàn bộ ngân hàng câu hỏi).
  final int? questionsPerExam;

  /// Số câu hỏi Đúng/Sai trong 1 đề (`null` = tự động phân bổ theo tỷ lệ ngân hàng).
  final int? trueFalseCount;

  bool get hasQuestions => questions.isNotEmpty;

  bool get hasFullWindow => openAt != null && closeAt != null;

  int get singleChoicePoolCount =>
      questions.where((q) => !q.isTrueFalse).length;

  int get trueFalsePoolCount => questions.where((q) => q.isTrueFalse).length;

  /// Số câu hỏi thực tế trong 1 đề thi.
  int get effectiveQuestionCount {
    if (questions.isEmpty) return 0;
    if (questionsPerExam == null || questionsPerExam! <= 0) {
      return questions.length;
    }
    return questionsPerExam!.clamp(1, questions.length);
  }

  /// Giới hạn hợp lệ `[min, max]` của số câu Đúng/Sai khi chọn [totalInExam] câu từ ngân hàng.
  static ({int min, int max}) trueFalseBoundsFor(
    int totalInExam, {
    required int totalPool,
    required int trueFalsePool,
  }) {
    if (totalInExam <= 0 || totalPool <= 0 || trueFalsePool <= 0) {
      return (min: 0, max: 0);
    }
    final clampedTotal = totalInExam.clamp(0, totalPool);
    final singleChoicePool = (totalPool - trueFalsePool).clamp(0, totalPool);
    final minTf = max(0, clampedTotal - singleChoicePool);
    final maxTf = min(clampedTotal, trueFalsePool);
    return (min: minTf, max: maxTf);
  }

  /// Tự động phân bổ số câu Đúng/Sai theo tỷ lệ ngân hàng khi giảng viên nhập số lượng câu hỏi.
  static int autoSplitTrueFalseCount(
    int totalInExam, {
    required int totalPool,
    required int trueFalsePool,
  }) {
    final bounds = trueFalseBoundsFor(
      totalInExam,
      totalPool: totalPool,
      trueFalsePool: trueFalsePool,
    );
    if (bounds.max <= 0) return 0;
    final clampedTotal = totalInExam.clamp(0, totalPool);
    final proportional = ((clampedTotal * trueFalsePool) / totalPool).round();
    return proportional.clamp(bounds.min, bounds.max);
  }

  /// Phân bổ số câu Trắc nghiệm và Đúng/Sai hiệu lực trong 1 đề thi.
  ({int total, int singleChoice, int trueFalse}) get effectiveDistribution {
    final total = effectiveQuestionCount;
    if (total == 0) {
      return (total: 0, singleChoice: 0, trueFalse: 0);
    }
    final tfPool = trueFalsePoolCount;
    final bounds = trueFalseBoundsFor(
      total,
      totalPool: questions.length,
      trueFalsePool: tfPool,
    );
    final rawTf =
        trueFalseCount ??
        autoSplitTrueFalseCount(
          total,
          totalPool: questions.length,
          trueFalsePool: tfPool,
        );
    final tf = rawTf.clamp(bounds.min, bounds.max);
    return (total: total, singleChoice: total - tf, trueFalse: tf);
  }

  /// Sinh danh sách câu hỏi cho một lượt làm bài theo cấu hình (số câu, phân bổ Đúng/Sai, đảo câu).
  List<ExamQuestion> generateAttemptQuestions({Random? random}) {
    if (questions.isEmpty) return const [];
    final dist = effectiveDistribution;
    final rng = random ?? Random();

    final scPool = questions.where((q) => !q.isTrueFalse).toList();
    final tfPool = questions.where((q) => q.isTrueFalse).toList();

    if (shuffleQuestions) {
      scPool.shuffle(rng);
      tfPool.shuffle(rng);
    }

    final picked = <ExamQuestion>[
      ...scPool.take(dist.singleChoice),
      ...tfPool.take(dist.trueFalse),
    ];

    if (shuffleQuestions) {
      picked.shuffle(rng);
    } else {
      final orderMap = <int, int>{
        for (var i = 0; i < questions.length; i++) questions[i].number: i,
      };
      picked.sort(
        (a, b) => (orderMap[a.number] ?? a.number).compareTo(
          orderMap[b.number] ?? b.number,
        ),
      );
    }

    return List<ExamQuestion>.unmodifiable(picked);
  }

  /// Lấy đúng danh sách câu hỏi (và đúng thứ tự) mà học sinh đã làm trong bài nộp [quizData].
  List<ExamQuestion> resolveQuestionsForSubmission(
    StudentQuizSubmissionData? quizData,
  ) {
    if (questions.isEmpty) return const [];
    final selectedNums = quizData?.selectedQuestionNumbers ?? const <int>[];
    if (selectedNums.isEmpty) return questions;

    final byNumber = <int, ExamQuestion>{
      for (final q in questions) q.number: q,
    };
    final resolved = <ExamQuestion>[];
    for (final num in selectedNums) {
      final q = byNumber[num];
      if (q != null) {
        resolved.add(q);
      }
    }
    return resolved.isNotEmpty ? resolved : questions;
  }

  /// Số phút làm bài hiệu lực (nếu chưa nhập riêng thì suy ra từ khoảng mở kíp hoặc mặc định 45 phút).
  int get effectiveDurationMinutes {
    if (durationMinutes != null && durationMinutes! > 0) {
      return durationMinutes!;
    }
    if (openAt != null && closeAt != null) {
      final diff = closeAt!.difference(openAt!).inMinutes;
      if (diff > 0) return diff.clamp(1, 300);
    }
    return defaultDurationMinutes;
  }

  /// Trạng thái khung thời gian mở kíp thi tại thời điểm [now].
  /// Bắt buộc có cả `openAt` ("Từ") và `closeAt` ("Đến") thì kíp thi mới được coi là đã mở lịch.
  ExamWindowStatus windowStatusAt(DateTime now) {
    if (openAt == null || closeAt == null) {
      return ExamWindowStatus.notScheduled;
    }
    if (now.isBefore(openAt!)) {
      return ExamWindowStatus.upcoming;
    }
    if (now.isAfter(closeAt!)) {
      return ExamWindowStatus.closed;
    }
    return ExamWindowStatus.open;
  }

  /// Kiểm tra học sinh có được phép vào làm bài tại thời điểm [now] hay không.
  bool isExamOpenAt(DateTime now) =>
      windowStatusAt(now) == ExamWindowStatus.open;

  /// Tính thời điểm thu bài tối đa khi học sinh bắt đầu làm lúc [startedAt]:
  /// lấy mốc sớm hơn giữa `startedAt + durationMinutes` và `closeAt`.
  DateTime computeDeadlineFrom(DateTime startedAt) {
    final byDuration = startedAt.add(
      Duration(minutes: effectiveDurationMinutes),
    );
    if (closeAt != null && closeAt!.isBefore(byDuration)) {
      return closeAt!;
    }
    return byDuration;
  }

  AssignmentExamConfig copyWith({
    String? note,
    DateTime? openAt,
    bool clearOpenAt = false,
    DateTime? closeAt,
    bool clearCloseAt = false,
    int? durationMinutes,
    bool clearDuration = false,
    String? sourceFileName,
    List<ExamQuestion>? questions,
    bool? shuffleQuestions,
    int? questionsPerExam,
    bool clearQuestionsPerExam = false,
    int? trueFalseCount,
    bool clearTrueFalseCount = false,
  }) {
    return AssignmentExamConfig(
      note: note ?? this.note,
      openAt: clearOpenAt ? null : (openAt ?? this.openAt),
      closeAt: clearCloseAt ? null : (closeAt ?? this.closeAt),
      durationMinutes: clearDuration
          ? null
          : (durationMinutes ?? this.durationMinutes),
      sourceFileName: sourceFileName ?? this.sourceFileName,
      questions: questions ?? this.questions,
      shuffleQuestions: shuffleQuestions ?? this.shuffleQuestions,
      questionsPerExam: clearQuestionsPerExam
          ? null
          : (questionsPerExam ?? this.questionsPerExam),
      trueFalseCount: clearTrueFalseCount
          ? null
          : (trueFalseCount ?? this.trueFalseCount),
    );
  }

  String encodeDescription() {
    final trimmedNote = note.trim();
    final payload = <String, dynamic>{
      if (trimmedNote.isNotEmpty) 'note': trimmedNote,
      if (openAt != null) 'openAt': openAt!.toUtc().toIso8601String(),
      if (closeAt != null) 'closeAt': closeAt!.toUtc().toIso8601String(),
      if (durationMinutes != null && durationMinutes! > 0)
        'durationMinutes': durationMinutes,
      if (sourceFileName != null && sourceFileName!.trim().isNotEmpty)
        'fileName': sourceFileName!.trim(),
      if (shuffleQuestions) 'shuffleQuestions': true,
      if (questionsPerExam != null && questionsPerExam! > 0)
        'questionsPerExam': questionsPerExam,
      if (trueFalseCount != null && trueFalseCount! >= 0)
        'trueFalseCount': trueFalseCount,
    };
    if (payload.isEmpty) return '';
    return jsonEncode(payload);
  }

  factory AssignmentExamConfig.fromAssignment(AssignmentModel assignment) {
    final columnQuestions = assignment.questionsJson
        .map(ExamQuestion.fromMap)
        .toList();
    final raw = assignment.description?.trim() ?? '';
    if (raw.startsWith('{') && raw.endsWith('}')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          final rawQuestions = map['questions'];
          final openAt = map['openAt'] == null
              ? null
              : DateTime.tryParse(map['openAt'].toString())?.toLocal();
          final closeAt = map['closeAt'] == null
              ? assignment.dueDate?.toLocal()
              : DateTime.tryParse(map['closeAt'].toString())?.toLocal();
          final durationMinutes = (map['durationMinutes'] as num?)?.toInt();
          final shuffleQuestions = map['shuffleQuestions'] == true;
          final questionsPerExam = (map['questionsPerExam'] as num?)?.toInt();
          final trueFalseCount = (map['trueFalseCount'] as num?)?.toInt();
          final legacyQuestions = rawQuestions is List
              ? rawQuestions
                    .whereType<Map>()
                    .map(
                      (e) =>
                          ExamQuestion.fromMap(Map<String, dynamic>.from(e)),
                    )
                    .toList()
              : const <ExamQuestion>[];
          final resolvedQuestions = columnQuestions.isNotEmpty
              ? columnQuestions
              : legacyQuestions;
          return AssignmentExamConfig(
            note: (map['note'] ?? map['text'])?.toString() ?? '',
            openAt: openAt,
            closeAt: closeAt,
            durationMinutes: durationMinutes,
            sourceFileName: map['fileName']?.toString(),
            questions: resolvedQuestions,
            shuffleQuestions: shuffleQuestions,
            questionsPerExam: questionsPerExam,
            trueFalseCount: trueFalseCount,
          );
        }
      } catch (_) {}
    }

    return AssignmentExamConfig(
      note: raw,
      closeAt: assignment.dueDate?.toLocal(),
      questions: columnQuestions,
    );
  }
}

/// Dữ liệu bài làm (trắc nghiệm, đúng/sai và vấn đáp) của học sinh lưu trong `submissions`.
class StudentQuizSubmissionData {
  const StudentQuizSubmissionData({
    required this.answers,
    this.trueFalseAnswers = const {},
    this.selectedQuestionNumbers = const [],
    this.note = '',
    this.autoSubmitted = false,
    this.submitReason,
    this.startedAt,
    this.submittedAt,
    this.autoScore,
    this.interviewCompleted = false,
    this.interviewCompletedAt,
    this.interviewScore,
    this.interviewAiSummary,
    this.interviewRecords = const [],
  });

  static const String _envelopeKey = '_methusQuizSubV1';

  /// Lý do nộp bài: `'manual'`, `'timeout'`, hoặc `'left_screen'`.
  static const String reasonManual = 'manual';
  static const String reasonTimeout = 'timeout';
  static const String reasonLeftScreen = 'left_screen';

  /// Map từ số thứ tự câu hỏi trong ngân hàng (`'1'`, `'2'`...) sang nhãn đáp án đã chọn (`'A'`, `'B'`...) cho câu trắc nghiệm 1 lựa chọn.
  final Map<String, String> answers;

  /// Map từ số thứ tự câu hỏi Đúng/Sai (`'3'`...) sang `{ 'A': true, 'B': false, ... }`.
  final Map<String, Map<String, bool>> trueFalseAnswers;

  /// Danh sách số thứ tự câu hỏi (theo thứ tự đã đảo/chọn) xuất hiện trong đề thi của thí sinh này.
  final List<int> selectedQuestionNumbers;

  final String note;
  final bool autoSubmitted;
  final String? submitReason;
  final DateTime? startedAt;
  final DateTime? submittedAt;
  final double? autoScore;
  final bool interviewCompleted;
  final DateTime? interviewCompletedAt;
  final double? interviewScore;
  final String? interviewAiSummary;
  final List<InterviewQuestionRecord> interviewRecords;

  bool get leftScreenAutoSubmit => submitReason == reasonLeftScreen;

  String? selectedFor(int questionNumber) => answers['$questionNumber'];

  Map<String, bool>? trueFalseFor(int questionNumber) =>
      trueFalseAnswers['$questionNumber'];

  bool? selectedTrueFalseFor(int questionNumber, String optionLabel) =>
      trueFalseAnswers['$questionNumber']?[optionLabel.trim().toUpperCase()];

  /// Kiểm tra học sinh đã trả lời câu hỏi [q] chưa (dù chỉ 1 ý đối với câu Đúng/Sai).
  bool isQuestionAnswered(ExamQuestion q) {
    if (q.isTrueFalse) {
      final map = trueFalseFor(q.number);
      return map != null && map.isNotEmpty;
    }
    final picked = selectedFor(q.number)?.trim();
    return picked != null && picked.isNotEmpty;
  }

  /// Danh sách câu hỏi vấn đáp bị đánh giá sai.
  List<InterviewQuestionRecord> get wrongInterviewRecords =>
      interviewRecords.where((r) => r.isCorrect == false).toList();

  StudentQuizSubmissionData copyWith({
    Map<String, String>? answers,
    Map<String, Map<String, bool>>? trueFalseAnswers,
    List<int>? selectedQuestionNumbers,
    String? note,
    bool? autoSubmitted,
    String? submitReason,
    DateTime? startedAt,
    DateTime? submittedAt,
    double? autoScore,
    bool? interviewCompleted,
    DateTime? interviewCompletedAt,
    double? interviewScore,
    String? interviewAiSummary,
    List<InterviewQuestionRecord>? interviewRecords,
  }) {
    return StudentQuizSubmissionData(
      answers: answers ?? this.answers,
      trueFalseAnswers: trueFalseAnswers ?? this.trueFalseAnswers,
      selectedQuestionNumbers:
          selectedQuestionNumbers ?? this.selectedQuestionNumbers,
      note: note ?? this.note,
      autoSubmitted: autoSubmitted ?? this.autoSubmitted,
      submitReason: submitReason ?? this.submitReason,
      startedAt: startedAt ?? this.startedAt,
      submittedAt: submittedAt ?? this.submittedAt,
      autoScore: autoScore ?? this.autoScore,
      interviewCompleted: interviewCompleted ?? this.interviewCompleted,
      interviewCompletedAt: interviewCompletedAt ?? this.interviewCompletedAt,
      interviewScore: interviewScore ?? this.interviewScore,
      interviewAiSummary: interviewAiSummary ?? this.interviewAiSummary,
      interviewRecords: interviewRecords ?? this.interviewRecords,
    );
  }

  /// Lưu bài làm trắc nghiệm & đúng/sai dưới dạng mảng JSONB có thứ tự theo đúng
  /// `selectedQuestionNumbers` (VD: 32, 26, 9, ...), gộp chung đáp án trắc nghiệm
  /// (`"A"`) và đúng/sai (`{"A": true, "B": false}`) vào cùng trường `answer`.
  List<Map<String, dynamic>> toQuizAnswersList() {
    final orderedNumbers = <int>[];
    final seen = <int>{};

    for (final qNum in selectedQuestionNumbers) {
      if (seen.add(qNum)) orderedNumbers.add(qNum);
    }

    final extraNumbers = <int>[];
    for (final key in [...answers.keys, ...trueFalseAnswers.keys]) {
      final parsed = int.tryParse(key.trim());
      if (parsed != null && seen.add(parsed)) {
        extraNumbers.add(parsed);
      }
    }
    extraNumbers.sort();
    orderedNumbers.addAll(extraNumbers);

    return orderedNumbers.map((qNum) {
      final key = '$qNum';
      final tfMap = trueFalseAnswers[key];
      final picked = answers[key]?.trim();
      final Object? answerValue;
      if (tfMap != null && tfMap.isNotEmpty) {
        final sortedKeys = tfMap.keys.toList()..sort();
        answerValue = <String, bool>{
          for (final k in sortedKeys) k: tfMap[k]!,
        };
      } else if (picked != null && picked.isNotEmpty) {
        answerValue = picked.toUpperCase();
      } else {
        answerValue = null;
      }
      return <String, dynamic>{'question': qNum, 'answer': answerValue};
    }).toList();
  }

  /// Chỉ lưu metadata bổ sung không có cột SQL riêng vào `submissions.content` (`JSONB`).
  /// Không ghi lặp `answers`, `autoScore`, `submitReason`, `interview_*` hay `interviewRecords`.
  Map<String, dynamic> toPayloadMap() => {
    if (startedAt != null) 'startedAt': startedAt!.toUtc().toIso8601String(),
    if (note.trim().isNotEmpty) 'note': note.trim(),
  };

  String encodeContent() {
    final map = toPayloadMap();
    if (map.isEmpty) return '';
    return jsonEncode(map);
  }

  static ({
    Map<String, String> answers,
    Map<String, Map<String, bool>> trueFalseAnswers,
    List<int> selectedQuestionNumbers,
    bool hasData,
  })
  _parseQuizAnswers(Object? raw) {
    if (raw == null) {
      return (
        answers: const <String, String>{},
        trueFalseAnswers: const <String, Map<String, bool>>{},
        selectedQuestionNumbers: const <int>[],
        hasData: false,
      );
    }

    // Định dạng mảng JSONB mới: [{ "question": 32, "answer": "C" | {"A": true} | null }, ...]
    if (raw is List) {
      final answers = <String, String>{};
      final trueFalseAnswers = <String, Map<String, bool>>{};
      final selectedQuestionNumbers = <int>[];
      final seen = <int>{};

      for (final item in raw) {
        if (item is! Map) continue;
        final rawQ = item['question'] ?? item['number'] ?? item['q'];
        final qNum = rawQ is num ? rawQ.toInt() : int.tryParse('$rawQ');
        if (qNum == null) continue;
        if (seen.add(qNum)) {
          selectedQuestionNumbers.add(qNum);
        }
        final qKey = '$qNum';
        final rawAns = item['answer'];
        if (rawAns is Map) {
          final inner = <String, bool>{};
          for (final entry in rawAns.entries) {
            final optKey = entry.key.toString().trim().toUpperCase();
            if (optKey.isNotEmpty && entry.value is bool) {
              inner[optKey] = entry.value as bool;
            }
          }
          if (inner.isNotEmpty) {
            trueFalseAnswers[qKey] = inner;
          }
        } else if (rawAns != null) {
          final val = rawAns.toString().trim().toUpperCase();
          if (val.isNotEmpty) {
            answers[qKey] = val;
          }
        }
      }

      return (
        answers: answers,
        trueFalseAnswers: trueFalseAnswers,
        selectedQuestionNumbers: selectedQuestionNumbers,
        hasData: selectedQuestionNumbers.isNotEmpty,
      );
    }

    // Tương thích ngược định dạng object cũ: { "answers": {...}, "trueFalseAnswers": {...}, "questionNumbers": [...] }
    if (raw is! Map || raw.isEmpty) {
      return (
        answers: const <String, String>{},
        trueFalseAnswers: const <String, Map<String, bool>>{},
        selectedQuestionNumbers: const <int>[],
        hasData: false,
      );
    }

    final rawAnswers = raw['answers'];
    if (rawAnswers is List) {
      return _parseQuizAnswers(rawAnswers);
    }

    final answers = <String, String>{};
    final trueFalseAnswers = <String, Map<String, bool>>{};
    if (rawAnswers is Map) {
      for (final entry in rawAnswers.entries) {
        final key = entry.key.toString().trim();
        if (key.isEmpty) continue;
        if (entry.value is Map) {
          final inner = <String, bool>{};
          for (final optEntry in (entry.value as Map).entries) {
            final optKey = optEntry.key.toString().trim().toUpperCase();
            if (optKey.isNotEmpty && optEntry.value is bool) {
              inner[optKey] = optEntry.value as bool;
            }
          }
          if (inner.isNotEmpty) {
            trueFalseAnswers[key] = inner;
          }
        } else {
          final val = entry.value?.toString().trim().toUpperCase() ?? '';
          if (val.isNotEmpty) {
            answers[key] = val;
          }
        }
      }
    }

    final rawTrueFalse = raw['trueFalseAnswers'];
    if (rawTrueFalse is Map) {
      for (final qEntry in rawTrueFalse.entries) {
        final qKey = qEntry.key.toString().trim();
        if (qKey.isEmpty || qEntry.value is! Map) continue;
        final inner = <String, bool>{};
        for (final optEntry in (qEntry.value as Map).entries) {
          final optKey = optEntry.key.toString().trim().toUpperCase();
          if (optKey.isNotEmpty && optEntry.value is bool) {
            inner[optKey] = optEntry.value as bool;
          }
        }
        if (inner.isNotEmpty) {
          trueFalseAnswers[qKey] = inner;
        }
      }
    }

    final rawQuestionNumbers = raw['questionNumbers'];
    final selectedQuestionNumbers = rawQuestionNumbers is List
        ? rawQuestionNumbers
              .map((e) => (e is num) ? e.toInt() : int.tryParse(e.toString()))
              .whereType<int>()
              .toList()
        : const <int>[];

    final hasData =
        raw.containsKey('answers') ||
        raw.containsKey('trueFalseAnswers') ||
        raw.containsKey('questionNumbers');

    return (
      answers: answers,
      trueFalseAnswers: trueFalseAnswers,
      selectedQuestionNumbers: selectedQuestionNumbers,
      hasData: hasData,
    );
  }

  static StudentQuizSubmissionData? tryParse(String? rawContent) {
    final raw = rawContent?.trim() ?? '';
    if (!raw.startsWith('{') || !raw.endsWith('}')) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final isQuizPayload =
          decoded[_envelopeKey] != null ||
          decoded.containsKey('startedAt') ||
          decoded.containsKey('answers') ||
          decoded.containsKey('trueFalseAnswers') ||
          decoded.containsKey('questionNumbers') ||
          decoded.containsKey('autoScore') ||
          decoded.containsKey('submitReason') ||
          decoded.containsKey('interviewCompleted') ||
          decoded.containsKey('interviewRecords') ||
          decoded.containsKey('vivaCompleted') ||
          decoded.containsKey('vivaRecords');
      if (!isQuizPayload) return null;

      final parsedQuiz = _parseQuizAnswers(decoded);
      final rawInterviewRecords =
          decoded['interviewRecords'] ?? decoded['vivaRecords'];
      final interviewRecords = rawInterviewRecords is List
          ? rawInterviewRecords
                .whereType<Map>()
                .map(
                  (e) => InterviewQuestionRecord.fromMap(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
          : const <InterviewQuestionRecord>[];
      final rawInterviewCompletedAt =
          decoded['interviewCompletedAt'] ?? decoded['vivaCompletedAt'];
      return StudentQuizSubmissionData(
        answers: parsedQuiz.answers,
        trueFalseAnswers: parsedQuiz.trueFalseAnswers,
        selectedQuestionNumbers: parsedQuiz.selectedQuestionNumbers,
        note: decoded['note']?.toString() ?? '',
        autoSubmitted: decoded['autoSubmitted'] == true,
        submitReason: decoded['submitReason']?.toString(),
        startedAt: decoded['startedAt'] == null
            ? null
            : DateTime.tryParse(decoded['startedAt'].toString())?.toLocal(),
        submittedAt: decoded['submittedAt'] == null
            ? null
            : DateTime.tryParse(decoded['submittedAt'].toString())?.toLocal(),
        autoScore: (decoded['autoScore'] as num?)?.toDouble(),
        interviewCompleted:
            decoded['interviewCompleted'] == true ||
            decoded['vivaCompleted'] == true,
        interviewCompletedAt: rawInterviewCompletedAt == null
            ? null
            : DateTime.tryParse(rawInterviewCompletedAt.toString())?.toLocal(),
        interviewScore:
            ((decoded['interviewScore'] ?? decoded['vivaScore']) as num?)
                ?.toDouble(),
        interviewAiSummary:
            (decoded['interviewAiSummary'] ?? decoded['vivaAiSummary'])
                ?.toString(),
        interviewRecords: interviewRecords,
      );
    } catch (_) {
      return null;
    }
  }

  /// Kết hợp dữ liệu chuẩn từ các cột SQL chuyên biệt (`quiz_answers`, `auto_score`,
  /// `submit_reason`, `submitted_at`, `interview_*`, bảng `interview_answers`) và metadata
  /// gọn trong `content` (`startedAt`, `note`), đồng thời tương thích ngược dữ liệu cũ.
  static StudentQuizSubmissionData? resolveFromSubmission(
    SubmissionModel sub,
  ) {
    final parsedQuiz = _parseQuizAnswers(sub.quizAnswers);
    final parsedContent = tryParse(sub.content);
    final hasSqlMeta =
        sub.autoScore != null ||
        (sub.submitReason != null && sub.submitReason!.trim().isNotEmpty);
    final hasSqlInterview =
        sub.interviewCompleted ||
        sub.interviewScore != null ||
        (sub.interviewAiFeedback != null &&
            sub.interviewAiFeedback!.trim().isNotEmpty) ||
        sub.interviewAnswers.isNotEmpty;

    if (!parsedQuiz.hasData &&
        !hasSqlMeta &&
        !hasSqlInterview &&
        parsedContent == null) {
      return null;
    }

    final effectiveReason =
        (sub.submitReason != null && sub.submitReason!.trim().isNotEmpty)
        ? sub.submitReason
        : parsedContent?.submitReason;
    final effectiveAutoSubmitted =
        effectiveReason == reasonTimeout ||
        effectiveReason == reasonLeftScreen ||
        (parsedContent?.autoSubmitted == true);
    final effectiveRecords = sub.interviewAnswers.isNotEmpty
        ? sub.interviewAnswers
        : (parsedContent?.interviewRecords ?? const <InterviewQuestionRecord>[]);
    final effectiveSummary =
        (sub.interviewAiFeedback != null &&
            sub.interviewAiFeedback!.trim().isNotEmpty)
        ? sub.interviewAiFeedback
        : parsedContent?.interviewAiSummary;

    return StudentQuizSubmissionData(
      answers: parsedQuiz.hasData
          ? parsedQuiz.answers
          : (parsedContent?.answers ?? const <String, String>{}),
      trueFalseAnswers: parsedQuiz.hasData
          ? parsedQuiz.trueFalseAnswers
          : (parsedContent?.trueFalseAnswers ??
                const <String, Map<String, bool>>{}),
      selectedQuestionNumbers: parsedQuiz.selectedQuestionNumbers.isNotEmpty
          ? parsedQuiz.selectedQuestionNumbers
          : (parsedContent?.selectedQuestionNumbers ?? const <int>[]),
      note: parsedContent?.note ?? '',
      autoSubmitted: effectiveAutoSubmitted,
      submitReason: effectiveReason,
      startedAt: parsedContent?.startedAt,
      submittedAt: sub.submittedAt ?? parsedContent?.submittedAt,
      autoScore: sub.autoScore ?? parsedContent?.autoScore,
      interviewCompleted:
          sub.interviewCompleted || (parsedContent?.interviewCompleted == true),
      interviewCompletedAt:
          sub.interviewCompletedAt ?? parsedContent?.interviewCompletedAt,
      interviewScore: sub.interviewScore ?? parsedContent?.interviewScore,
      interviewAiSummary: effectiveSummary,
      interviewRecords: effectiveRecords,
    );
  }

  /// Chấm điểm tự động dựa trên đáp án chuẩn của đề thi và thang điểm [maxScore].
  /// - Điểm số chia đều cho tất cả các câu hỏi (`maxScore / questions.length`).
  /// - Câu trắc nghiệm 1 lựa chọn: đúng đáp án = trọn điểm câu.
  /// - Câu Đúng/Sai nhiều ý: chỉ được điểm khi trả lời đúng hết tất cả các ý.
  QuizEvaluationResult evaluate(
    List<ExamQuestion> questions, {
    required double maxScore,
  }) {
    if (questions.isEmpty) {
      return (
        answeredCount: answers.length + trueFalseAnswers.length,
        correctCount: 0,
        totalQuestions: 0,
        autoScore: autoScore ?? 0,
      );
    }
    var answered = 0;
    var correct = 0;
    for (final q in questions) {
      if (q.isTrueFalse) {
        final tfMap = trueFalseFor(q.number);
        if (tfMap != null && tfMap.isNotEmpty) {
          answered++;
        }
        if (q.options.isNotEmpty) {
          var matched = 0;
          for (final opt in q.options) {
            final pick = selectedTrueFalseFor(q.number, opt.label);
            if (pick != null && pick == opt.isCorrect) {
              matched++;
            }
          }
          if (matched == q.options.length) {
            correct++;
          }
        }
      } else {
        final picked = selectedFor(q.number)?.toUpperCase();
        if (picked != null && picked.isNotEmpty) {
          answered++;
          final right = q.correctLabel?.toUpperCase();
          if (right != null && picked == right) {
            correct++;
          }
        }
      }
    }
    final rawScore = (correct / questions.length) * maxScore;
    final roundedScore = double.parse(rawScore.toStringAsFixed(2));
    return (
      answeredCount: answered,
      correctCount: correct,
      totalQuestions: questions.length,
      autoScore: roundedScore,
    );
  }

  /// Trả về danh sách các câu hỏi học sinh làm sai hoặc chưa hoàn thành đủ ý.
  List<ExamQuestion> wrongQuestionsFrom(List<ExamQuestion> questions) {
    return questions.where((q) {
      if (q.isTrueFalse) {
        if (q.options.isEmpty) return false;
        for (final opt in q.options) {
          final pick = selectedTrueFalseFor(q.number, opt.label);
          if (pick == null || pick != opt.isCorrect) {
            return true;
          }
        }
        return false;
      }
      final right = q.correctLabel?.trim().toUpperCase();
      if (right == null || right.isEmpty) return false;
      final picked = selectedFor(q.number)?.trim().toUpperCase();
      return picked == null || picked.isEmpty || picked != right;
    }).toList();
  }
}

/// Sắp xếp danh sách bài tập theo `created_at` tăng dần (cũ nhất đứng trước),
/// dự phòng theo `assignmentCode` khi thiếu `createdAt`.
List<AssignmentModel> sortAssignmentsByCreatedAt(
  Iterable<AssignmentModel> items,
) {
  return List<AssignmentModel>.from(items)..sort((a, b) {
    final aTime = a.createdAt;
    final bTime = b.createdAt;
    if (aTime != null && bTime != null) {
      return aTime.compareTo(bTime);
    }
    if (aTime != null) return -1;
    if (bTime != null) return 1;
    return (a.assignmentCode ?? 0).compareTo(b.assignmentCode ?? 0);
  });
}

/// Lấy điểm hiệu lực của một bài nộp: ưu tiên điểm giảng viên lưu trong DB (`sub.score`),
/// nếu chưa có thì trả về điểm chấm tự động từ đáp án trắc nghiệm.
double? resolveSubmissionScore(
  SubmissionModel sub,
  AssignmentExamConfig examConfig, {
  required double maxScore,
}) {
  if (sub.score != null) return sub.score;
  final quiz = StudentQuizSubmissionData.resolveFromSubmission(sub);
  if (quiz == null) return null;
  final examQuestions = examConfig.resolveQuestionsForSubmission(quiz);
  if (examQuestions.isNotEmpty) {
    return quiz.evaluate(examQuestions, maxScore: maxScore).autoScore;
  }
  return quiz.autoScore;
}
