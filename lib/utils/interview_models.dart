/// Một câu hỏi và phần trả lời trong phiên vấn đáp AI của học sinh
/// (tương ứng một dòng trong bảng `public.interview_answers`).
class InterviewQuestionRecord {
  const InterviewQuestionRecord({
    this.id,
    this.submissionId,
    required this.number,
    required this.question,
    this.studentAnswer,
    this.expectedAnswer,
    this.isCorrect,
    this.aiFeedback,
    this.lecturerFeedback,
  });

  final String? id;
  final String? submissionId;
  final int number;
  final String question;
  final String? studentAnswer;
  final String? expectedAnswer;
  final bool? isCorrect;
  final String? aiFeedback;
  final String? lecturerFeedback;

  InterviewQuestionRecord copyWith({
    String? id,
    String? submissionId,
    int? number,
    String? question,
    String? studentAnswer,
    String? expectedAnswer,
    bool? isCorrect,
    bool clearIsCorrect = false,
    String? aiFeedback,
    String? lecturerFeedback,
  }) {
    return InterviewQuestionRecord(
      id: id ?? this.id,
      submissionId: submissionId ?? this.submissionId,
      number: number ?? this.number,
      question: question ?? this.question,
      studentAnswer: studentAnswer ?? this.studentAnswer,
      expectedAnswer: expectedAnswer ?? this.expectedAnswer,
      isCorrect: clearIsCorrect ? null : (isCorrect ?? this.isCorrect),
      aiFeedback: aiFeedback ?? this.aiFeedback,
      lecturerFeedback: lecturerFeedback ?? this.lecturerFeedback,
    );
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    if (submissionId != null) 'submissionId': submissionId,
    'number': number,
    'question': question,
    if (studentAnswer != null && studentAnswer!.trim().isNotEmpty)
      'studentAnswer': studentAnswer!.trim(),
    if (expectedAnswer != null && expectedAnswer!.trim().isNotEmpty)
      'expectedAnswer': expectedAnswer!.trim(),
    if (isCorrect != null) 'isCorrect': isCorrect,
    if (aiFeedback != null && aiFeedback!.trim().isNotEmpty)
      'aiFeedback': aiFeedback!.trim(),
    if (lecturerFeedback != null && lecturerFeedback!.trim().isNotEmpty)
      'lecturerFeedback': lecturerFeedback!.trim(),
  };

  factory InterviewQuestionRecord.fromMap(Map<String, dynamic> map) {
    final rawNum = map['number'] ?? map['question_number'];
    return InterviewQuestionRecord(
      id: map['id']?.toString(),
      submissionId: (map['submissionId'] ?? map['submission_id'])?.toString(),
      number: (rawNum as num?)?.toInt() ?? 1,
      question: (map['question'] ?? map['question_text'])?.toString() ?? '',
      studentAnswer:
          (map['studentAnswer'] ?? map['student_answer'])?.toString(),
      expectedAnswer:
          (map['expectedAnswer'] ?? map['expected_answer'])?.toString(),
      isCorrect: (map['isCorrect'] ?? map['is_correct']) is bool
          ? (map['isCorrect'] ?? map['is_correct']) as bool
          : null,
      aiFeedback: (map['aiFeedback'] ?? map['ai_feedback'])?.toString(),
      lecturerFeedback:
          (map['lecturerFeedback'] ?? map['lecturer_feedback'])?.toString(),
    );
  }
}
