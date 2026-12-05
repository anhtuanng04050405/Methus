import 'package:demo_app/utils/viva_models.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

export 'package:demo_app/utils/viva_models.dart';

/// Dịch vụ CRUD cho bảng `public.viva_answers` (bài làm vấn đáp chi tiết của học sinh).
class VivaAnswersService {
  VivaAnswersService({this.client});

  final SupabaseClient? client;

  SupabaseClient get _supabase => client ?? Supabase.instance.client;

  static bool isMissingSchemaError(Object error) {
    final msg = error.toString();
    return msg.contains('PGRST205') ||
        msg.contains('PGRST204') ||
        msg.contains('42P01') ||
        msg.contains('42703');
  }

  Future<List<VivaQuestionRecord>> getBySubmission(String submissionId) async {
    try {
      final rows = await _supabase
          .from('viva_answers')
          .select()
          .eq('submission_id', submissionId)
          .order('question_number', ascending: true);
      return rows.map(VivaQuestionRecord.fromMap).toList();
    } catch (error) {
      if (isMissingSchemaError(error)) return const [];
      rethrow;
    }
  }

  /// Học sinh lưu các câu trả lời vấn đáp vào bảng `public.viva_answers`.
  Future<List<VivaQuestionRecord>> upsertAnswers({
    required String submissionId,
    required List<VivaQuestionRecord> records,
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
          .from('viva_answers')
          .upsert(payload, onConflict: 'submission_id,question_number')
          .select()
          .order('question_number', ascending: true);
      return rows.map(VivaQuestionRecord.fromMap).toList();
    } catch (error) {
      if (isMissingSchemaError(error)) return records;
      rethrow;
    }
  }

  /// Giảng viên đánh giá / nhận xét một câu vấn đáp của học sinh.
  Future<VivaQuestionRecord?> reviewAnswer({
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
          .from('viva_answers')
          .upsert(payload, onConflict: 'submission_id,question_number')
          .select()
          .single();
      return VivaQuestionRecord.fromMap(row);
    } catch (error) {
      if (isMissingSchemaError(error)) return null;
      rethrow;
    }
  }
}
