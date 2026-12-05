import 'package:demo_app/utils/interview_models.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

export 'package:demo_app/utils/interview_models.dart';

/// Dịch vụ CRUD cho bảng `public.interview_answers` (bài làm vấn đáp chi tiết của học sinh).
class InterviewAnswersService {
  InterviewAnswersService({this.client});

  final SupabaseClient? client;

  SupabaseClient get _supabase => client ?? Supabase.instance.client;

  static bool isMissingSchemaError(Object error) {
    final msg = error.toString();
    return msg.contains('PGRST205') ||
        msg.contains('PGRST204') ||
        msg.contains('42P01') ||
        msg.contains('42703');
  }

  Future<List<InterviewQuestionRecord>> getBySubmission(
    String submissionId,
  ) async {
    try {
      final rows = await _supabase
          .from('interview_answers')
          .select()
          .eq('submission_id', submissionId)
          .order('question_number', ascending: true);
      return rows.map(InterviewQuestionRecord.fromMap).toList();
    } catch (error) {
      if (isMissingSchemaError(error)) return const [];
      rethrow;
    }
  }

  /// Học sinh lưu các câu trả lời vấn đáp vào bảng `public.interview_answers`.
  Future<List<InterviewQuestionRecord>> upsertAnswers({
    required String submissionId,
    required List<InterviewQuestionRecord> records,
  }) async {
    if (records.isEmpty) return const [];
    final payload = records
        .map(
          (r) => {
            'submission_id': submissionId,
            'question_number': r.number,
            'question_text': r.question,
            if (r.studentAnswer != null && r.studentAnswer!.trim().isNotEmpty)
              'student_answer': r.studentAnswer!.trim(),
          },
        )
        .toList();
    try {
      final rows = await _supabase
          .from('interview_answers')
          .upsert(payload, onConflict: 'submission_id,question_number')
          .select()
          .order('question_number', ascending: true);
      return rows.map(InterviewQuestionRecord.fromMap).toList();
    } catch (error) {
      if (isMissingSchemaError(error)) return records;
      rethrow;
    }
  }

  /// Giảng viên đánh giá / nhận xét một câu vấn đáp của học sinh.
  Future<InterviewQuestionRecord?> reviewAnswer({
    required String submissionId,
    required int questionNumber,
    required String questionText,
    bool? isCorrect,
    String? expectedAnswer,
    String? lecturerFeedback,
  }) async {
    final payload = <String, dynamic>{
      'submission_id': submissionId,
      'question_number': questionNumber,
      'question_text': questionText,
      'is_correct': ?isCorrect,
      if (expectedAnswer != null)
        'expected_answer': expectedAnswer.trim().isEmpty
            ? null
            : expectedAnswer.trim(),
      if (lecturerFeedback != null)
        'lecturer_feedback': lecturerFeedback.trim().isEmpty
            ? null
            : lecturerFeedback.trim(),
    };
    try {
      final row = await _supabase
          .from('interview_answers')
          .upsert(payload, onConflict: 'submission_id,question_number')
          .select()
          .single();
      return InterviewQuestionRecord.fromMap(row);
    } catch (error) {
      if (isMissingSchemaError(error)) return null;
      rethrow;
    }
  }
}
