import 'package:flutter/foundation.dart';

/// Một đề ôn tập trong kho đề (Giải tích 1, Giải tích 2, Đại số tuyến tính).
class ExamBankItem {
  ExamBankItem({
    required this.id,
    required this.subject,
    required this.topic,
    required this.title,
    required this.durationMinutes,
    required this.questionCount,
    this.isApprovedByLecturer = true,
  });

  final String id;
  final String subject;
  final String topic;
  final String title;
  final int durationMinutes;
  final int questionCount;
  bool isApprovedByLecturer;
}

/// Câu sai được đồng bộ từ chuỗi luyện thi F02 sang `/sv/cau-sai` và `/gv/lop`.
class WrongQuestionItem {
  WrongQuestionItem({
    required this.id,
    required this.subject,
    required this.topic,
    required this.prompt,
    required this.studentAnswer,
    required this.correctSolution,
    required this.understandingPercent,
    required this.recordedAt,
    this.reviewed = false,
  });

  final String id;
  final String subject;
  final String topic;
  final String prompt;
  final String studentAnswer;
  final String correctSolution;
  final int understandingPercent;
  final DateTime recordedAt;
  bool reviewed;
}

/// Trạng thái kiểm duyệt câu hỏi Hỏi đáp (`/gv/duyet`).
enum QaModerationStatus { pending, approved, merged, hidden }

/// Một mục Hỏi đáp giữa Sinh viên và Giảng viên / Gia sư AI.
class QaQuestionItem {
  QaQuestionItem({
    required this.id,
    required this.studentName,
    required this.subject,
    required this.question,
    required this.createdAt,
    this.status = QaModerationStatus.pending,
    this.answer,
    this.mergedIntoId,
  });

  final String id;
  final String studentName;
  final String subject;
  final String question;
  final DateTime createdAt;
  QaModerationStatus status;
  String? answer;
  String? mergedIntoId;
}

/// Bộ lưu trạng thái học tập đồng bộ giữa không gian Sinh viên (`/sv/*`)
/// và không gian Giảng viên (`/gv/*`) trong phiên chạy ứng dụng.
class LearningHubStore extends ChangeNotifier {
  LearningHubStore._();

  static final LearningHubStore instance = LearningHubStore._();

  bool surveyCompleted = false;
  Set<String> selectedFocusSubjects = {'Giải tích 1'};
  int studyStreakDays = 5;

  final Map<String, double> masteryBySubject = {
    'Giải tích 1': 0.68,
    'Giải tích 2': 0.56,
    'Đại số tuyến tính': 0.74,
  };

  final List<ExamBankItem> examBank = _createDefaultExams();
  final List<WrongQuestionItem> wrongQuestions = _createDefaultWrongQuestions();
  final List<QaQuestionItem> qaItems = _createDefaultQaItems();

  static List<ExamBankItem> _createDefaultExams() => [
    ExamBankItem(
      id: 'gt1-lim',
      subject: 'Giải tích 1',
      topic: 'Giới hạn',
      title: 'Đề ôn Giải tích 1 - Giới hạn & Liên tục (F02)',
      durationMinutes: 25,
      questionCount: 5,
      isApprovedByLecturer: true,
    ),
    ExamBankItem(
      id: 'gt1-der',
      subject: 'Giải tích 1',
      topic: 'Đạo hàm',
      title: 'Đề ôn Giải tích 1 - Đạo hàm & Khai triển Taylor',
      durationMinutes: 30,
      questionCount: 6,
      isApprovedByLecturer: true,
    ),
    ExamBankItem(
      id: 'gt1-int',
      subject: 'Giải tích 1',
      topic: 'Tích phân',
      title: 'Đề ôn Giải tích 1 - Tích phân xác định & Suy rộng',
      durationMinutes: 35,
      questionCount: 5,
      isApprovedByLecturer: true,
    ),
    ExamBankItem(
      id: 'gt2-multi',
      subject: 'Giải tích 2',
      topic: 'Tích phân bội',
      title: 'Đề ôn Giải tích 2 - Đạo hàm riêng & Tích phân kép',
      durationMinutes: 40,
      questionCount: 6,
      isApprovedByLecturer: false,
    ),
    ExamBankItem(
      id: 'ds-matrix',
      subject: 'Đại số tuyến tính',
      topic: 'Ma trận & Hệ phương trình',
      title: 'Đề ôn Đại số - Hạng ma trận & Không gian vectơ',
      durationMinutes: 30,
      questionCount: 8,
      isApprovedByLecturer: true,
    ),
  ];

  static List<WrongQuestionItem> _createDefaultWrongQuestions() => [
    WrongQuestionItem(
      id: 'wq-init-1',
      subject: 'Giải tích 1',
      topic: 'Giới hạn',
      prompt: 'Tính giới hạn lim(x→0) (sin(3x) - 3x) / x³',
      studentAnswer: 'Áp dụng thay sin(3x) ~ 3x nên ra 0',
      correctSolution:
          'Không được thay tương đương trong hiệu khi triệt tiêu bậc 1. Dùng khai triển Taylor: sin(3x) = 3x - (3x)³/6 + o(x³) ⇒ kết quả = -27/6 = -9/2.',
      understandingPercent: 55,
      recordedAt: DateTime.now().subtract(const Duration(hours: 6)),
    ),
  ];

  static List<QaQuestionItem> _createDefaultQaItems() => [
    QaQuestionItem(
      id: 'qa-1',
      studentName: 'Nguyễn Minh Anh',
      subject: 'Giải tích 1',
      question:
          'Khi nào được áp dụng quy tắc L’Hôpital và khi nào bắt buộc phải dùng khai triển Taylor?',
      createdAt: DateTime.now().subtract(const Duration(hours: 3)),
      status: QaModerationStatus.pending,
    ),
    QaQuestionItem(
      id: 'qa-2',
      studentName: 'Trần Quốc Bảo',
      subject: 'Đại số tuyến tính',
      question:
          'Cách kiểm tra nhanh một hệ vectơ có phải là cơ sở của R³ hay không?',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      status: QaModerationStatus.approved,
      answer:
          'Lập ma trận vuông 3×3 từ 3 vectơ và tính định thức det(A). Nếu det(A) ≠ 0 thì hệ độc lập tuyến tính và tạo thành cơ sở của R³.',
    ),
  ];

  void completeSurvey(Set<String> subjects) {
    surveyCompleted = true;
    if (subjects.isNotEmpty) {
      selectedFocusSubjects = Set<String>.from(subjects);
    }
    notifyListeners();
  }

  void skipSurvey() {
    surveyCompleted = true;
    notifyListeners();
  }

  /// Hậu xử lý đồng bộ sau Bước 6 của luồng Giải tích 1 (F02).
  void recordPracticeResult({
    required String subject,
    required String topic,
    required double scoreOutOfTen,
    required int understandingPercent,
    WrongQuestionItem? wrongItem,
  }) {
    final prev = masteryBySubject[subject] ?? 0.5;
    final blended =
        ((prev * 0.6) + ((scoreOutOfTen / 10.0) * 0.25) + ((understandingPercent / 100.0) * 0.15))
            .clamp(0.1, 1.0);
    masteryBySubject[subject] = blended;
    studyStreakDays += 1;

    if (wrongItem != null) {
      wrongQuestions.insert(0, wrongItem);
    }
    notifyListeners();
  }

  void toggleWrongQuestionReviewed(String id) {
    final idx = wrongQuestions.indexWhere((e) => e.id == id);
    if (idx != -1) {
      wrongQuestions[idx].reviewed = !wrongQuestions[idx].reviewed;
      notifyListeners();
    }
  }

  void toggleExamApproval(String examId) {
    final idx = examBank.indexWhere((e) => e.id == examId);
    if (idx != -1) {
      examBank[idx].isApprovedByLecturer = !examBank[idx].isApprovedByLecturer;
      notifyListeners();
    }
  }

  void addCustomExam({
    required String subject,
    required String topic,
    required String title,
    int durationMinutes = 30,
    int questionCount = 5,
  }) {
    examBank.insert(
      0,
      ExamBankItem(
        id: 'exam-${DateTime.now().millisecondsSinceEpoch}',
        subject: subject,
        topic: topic,
        title: title.trim(),
        durationMinutes: durationMinutes,
        questionCount: questionCount,
        isApprovedByLecturer: true,
      ),
    );
    notifyListeners();
  }

  void submitStudentQuestion({
    required String studentName,
    required String subject,
    required String question,
  }) {
    qaItems.insert(
      0,
      QaQuestionItem(
        id: 'qa-${DateTime.now().millisecondsSinceEpoch}',
        studentName: studentName,
        subject: subject,
        question: question.trim(),
        createdAt: DateTime.now(),
        status: QaModerationStatus.pending,
      ),
    );
    notifyListeners();
  }

  void moderateQa(
    String id, {
    required QaModerationStatus status,
    String? answer,
    String? mergedIntoId,
  }) {
    final idx = qaItems.indexWhere((e) => e.id == id);
    if (idx != -1) {
      qaItems[idx].status = status;
      if (answer != null) {
        qaItems[idx].answer = answer.trim().isEmpty ? null : answer.trim();
      }
      if (mergedIntoId != null) {
        qaItems[idx].mergedIntoId = mergedIntoId;
      }
      notifyListeners();
    }
  }

  void reset() {
    surveyCompleted = false;
    selectedFocusSubjects = {'Giải tích 1'};
    studyStreakDays = 5;
    masteryBySubject
      ..clear()
      ..addAll({
        'Giải tích 1': 0.68,
        'Giải tích 2': 0.56,
        'Đại số tuyến tính': 0.74,
      });
    examBank
      ..clear()
      ..addAll(_createDefaultExams());
    wrongQuestions
      ..clear()
      ..addAll(_createDefaultWrongQuestions());
    qaItems
      ..clear()
      ..addAll(_createDefaultQaItems());
    notifyListeners();
  }
}
