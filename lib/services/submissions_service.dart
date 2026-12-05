import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/viva_models.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

export 'package:demo_app/utils/viva_models.dart';

/// Model ánh xạ một dòng trong bảng `public.submissions`.
class SubmissionModel {
  const SubmissionModel({
    required this.id,
    required this.assignmentId,
    required this.studentId,
    this.fileUrl,
    this.content,
    this.quizAnswers,
    this.autoScore,
    this.submitReason,
    this.score,
    this.feedback,
    this.vivaCompleted = false,
    this.vivaCompletedAt,
    this.vivaScore,
    this.vivaAiFeedback,
    this.vivaAnswers = const [],
    this.submittedAt,
    this.student,
  });

  final String id;
  final String assignmentId;
  final String studentId;
  final String? fileUrl;
  final String? content;
  final Map<String, dynamic>? quizAnswers;
  final double? autoScore;
  final String? submitReason;
  final double? score;
  final String? feedback;
  final bool vivaCompleted;
  final DateTime? vivaCompletedAt;
  final double? vivaScore;
  final String? vivaAiFeedback;
  final List<VivaQuestionRecord> vivaAnswers;
  final DateTime? submittedAt;
  final UserProfile? student;

  bool get isGraded => score != null;

  factory SubmissionModel.fromMap(Map<String, dynamic> map) {
    final rawStudent = map['student'] ?? map['profiles'];
    final rawQuiz = map['quiz_answers'];
    final rawVivaList = map['viva_answers'];
    final vivaAnswers = rawVivaList is List
        ? (rawVivaList
              .whereType<Map>()
              .map(
                (e) => VivaQuestionRecord.fromMap(Map<String, dynamic>.from(e)),
              )
              .toList()
            ..sort((a, b) => a.number.compareTo(b.number)))
        : const <VivaQuestionRecord>[];
    return SubmissionModel(
      id: map['id']?.toString() ?? '',
      assignmentId: map['assignment_id']?.toString() ?? '',
      studentId: map['student_id']?.toString() ?? '',
      fileUrl: map['file_url']?.toString(),
      content: map['content']?.toString(),
      quizAnswers: rawQuiz is Map
          ? Map<String, dynamic>.from(rawQuiz)
          : null,
      autoScore: (map['auto_score'] as num?)?.toDouble(),
      submitReason: map['submit_reason']?.toString(),
      score: (map['score'] as num?)?.toDouble(),
      feedback: map['feedback']?.toString(),
      vivaCompleted: map['viva_completed'] == true,
      vivaCompletedAt: map['viva_completed_at'] == null
          ? null
          : DateTime.tryParse(map['viva_completed_at'].toString())?.toLocal(),
      vivaScore: (map['viva_score'] as num?)?.toDouble(),
      vivaAiFeedback: map['viva_ai_feedback']?.toString(),
      vivaAnswers: vivaAnswers,
      submittedAt: map['submitted_at'] == null
          ? null
          : DateTime.tryParse(map['submitted_at'].toString())?.toLocal(),
      student: rawStudent is Map<String, dynamic>
          ? UserProfile.fromMap(rawStudent)
          : null,
    );
  }
}

/// Dịch vụ CRUD cho bảng `public.submissions`.
class SubmissionsService {
  SubmissionsService({this.client});

  final SupabaseClient? client;

  SupabaseClient get _supabase => client ?? Supabase.instance.client;

  static const _selectWithViva =
      '*, student:profiles!student_id(*), viva_answers(*)';
  static const _selectLegacy = '*, student:profiles!student_id(*)';

  static bool _isMissingSchemaError(Object error) {
    final msg = error.toString();
    return msg.contains('PGRST204') ||
        msg.contains('PGRST205') ||
        msg.contains('PGRST200') ||
        msg.contains('42703') ||
        msg.contains('42P01');
  }

  Future<List<SubmissionModel>> getAll() async {
    try {
      final rows = await _supabase
          .from('submissions')
          .select(_selectWithViva)
          .order('submitted_at', ascending: false);
      return rows.map(SubmissionModel.fromMap).toList();
    } catch (error) {
      if (!_isMissingSchemaError(error)) rethrow;
      final rows = await _supabase
          .from('submissions')
          .select(_selectLegacy)
          .order('submitted_at', ascending: false);
      return rows.map(SubmissionModel.fromMap).toList();
    }
  }

  Future<SubmissionModel?> getById(String id) async {
    try {
      final row = await _supabase
          .from('submissions')
          .select(_selectWithViva)
          .eq('id', id)
          .maybeSingle();
      return row == null ? null : SubmissionModel.fromMap(row);
    } catch (error) {
      if (!_isMissingSchemaError(error)) rethrow;
      final row = await _supabase
          .from('submissions')
          .select(_selectLegacy)
          .eq('id', id)
          .maybeSingle();
      return row == null ? null : SubmissionModel.fromMap(row);
    }
  }

  Future<List<SubmissionModel>> getByAssignment(String assignmentId) async {
    try {
      final rows = await _supabase
          .from('submissions')
          .select(_selectWithViva)
          .eq('assignment_id', assignmentId)
          .order('submitted_at', ascending: false);
      return rows.map(SubmissionModel.fromMap).toList();
    } catch (error) {
      if (!_isMissingSchemaError(error)) rethrow;
      final rows = await _supabase
          .from('submissions')
          .select(_selectLegacy)
          .eq('assignment_id', assignmentId)
          .order('submitted_at', ascending: false);
      return rows.map(SubmissionModel.fromMap).toList();
    }
  }

  Future<List<SubmissionModel>> getByAssignments(
    List<String> assignmentIds,
  ) async {
    if (assignmentIds.isEmpty) return [];
    try {
      final rows = await _supabase
          .from('submissions')
          .select(_selectWithViva)
          .inFilter('assignment_id', assignmentIds)
          .order('submitted_at', ascending: false);
      return rows.map(SubmissionModel.fromMap).toList();
    } catch (error) {
      if (!_isMissingSchemaError(error)) rethrow;
      final rows = await _supabase
          .from('submissions')
          .select(_selectLegacy)
          .inFilter('assignment_id', assignmentIds)
          .order('submitted_at', ascending: false);
      return rows.map(SubmissionModel.fromMap).toList();
    }
  }

  Future<SubmissionModel?> getByAssignmentAndStudent({
    required String assignmentId,
    required String studentId,
  }) async {
    try {
      final row = await _supabase
          .from('submissions')
          .select(_selectWithViva)
          .eq('assignment_id', assignmentId)
          .eq('student_id', studentId)
          .maybeSingle();
      return row == null ? null : SubmissionModel.fromMap(row);
    } catch (error) {
      if (!_isMissingSchemaError(error)) rethrow;
      final row = await _supabase
          .from('submissions')
          .select(_selectLegacy)
          .eq('assignment_id', assignmentId)
          .eq('student_id', studentId)
          .maybeSingle();
      return row == null ? null : SubmissionModel.fromMap(row);
    }
  }

  Future<List<SubmissionModel>> getByStudent(String studentId) async {
    try {
      final rows = await _supabase
          .from('submissions')
          .select('*, viva_answers(*)')
          .eq('student_id', studentId)
          .order('submitted_at', ascending: false);
      return rows.map(SubmissionModel.fromMap).toList();
    } catch (error) {
      if (!_isMissingSchemaError(error)) rethrow;
      final rows = await _supabase
          .from('submissions')
          .select()
          .eq('student_id', studentId)
          .order('submitted_at', ascending: false);
      return rows.map(SubmissionModel.fromMap).toList();
    }
  }

  Future<SubmissionModel> create({
    required String assignmentId,
    required String studentId,
    String? fileUrl,
    String? content,
    Map<String, dynamic>? quizAnswers,
    double? autoScore,
    String? submitReason,
  }) async {
    final basePayload = <String, dynamic>{
      'assignment_id': assignmentId,
      'student_id': studentId,
      if (fileUrl != null && fileUrl.trim().isNotEmpty)
        'file_url': fileUrl.trim(),
      if (content != null && content.trim().isNotEmpty)
        'content': content.trim(),
    };
    final v2Payload = <String, dynamic>{
      ...basePayload,
      'quiz_answers': ?quizAnswers,
      'auto_score': ?autoScore,
      if (submitReason != null && submitReason.trim().isNotEmpty)
        'submit_reason': submitReason.trim(),
    };
    try {
      final row = await _supabase
          .from('submissions')
          .insert(v2Payload)
          .select()
          .single();
      return SubmissionModel.fromMap(row);
    } catch (error) {
      if (!_isMissingSchemaError(error)) rethrow;
      final row = await _supabase
          .from('submissions')
          .insert(basePayload)
          .select()
          .single();
      return SubmissionModel.fromMap(row);
    }
  }

  /// Tạo mới hoặc cập nhật bài nộp của sinh viên cho một bài tập.
  Future<SubmissionModel> upsertSubmission({
    required String assignmentId,
    required String studentId,
    String? fileUrl,
    String? content,
  }) async {
    final row = await _supabase
        .from('submissions')
        .upsert(
          {
            'assignment_id': assignmentId,
            'student_id': studentId,
            'file_url': fileUrl != null && fileUrl.trim().isNotEmpty
                ? fileUrl.trim()
                : null,
            'content': content != null && content.trim().isNotEmpty
                ? content.trim()
                : null,
            'submitted_at': DateTime.now().toUtc().toIso8601String(),
          },
          onConflict: 'assignment_id,student_id',
        )
        .select()
        .single();
    return SubmissionModel.fromMap(row);
  }

  Future<SubmissionModel> update(
    String id, {
    String? fileUrl,
    String? content,
    double? score,
    String? feedback,
    Map<String, dynamic>? quizAnswers,
    double? autoScore,
    String? submitReason,
    bool? vivaCompleted,
    DateTime? vivaCompletedAt,
    double? vivaScore,
    String? vivaAiFeedback,
  }) async {
    final basePayload = <String, dynamic>{
      if (fileUrl != null)
        'file_url': fileUrl.trim().isEmpty ? null : fileUrl.trim(),
      if (content != null)
        'content': content.trim().isEmpty ? null : content.trim(),
      'score': ?score,
      if (feedback != null)
        'feedback': feedback.trim().isEmpty ? null : feedback.trim(),
    };
    final v2Payload = <String, dynamic>{
      ...basePayload,
      'quiz_answers': ?quizAnswers,
      'auto_score': ?autoScore,
      'submit_reason': ?submitReason,
      'viva_completed': ?vivaCompleted,
      if (vivaCompletedAt != null)
        'viva_completed_at': vivaCompletedAt.toUtc().toIso8601String(),
      'viva_score': ?vivaScore,
      if (vivaAiFeedback != null)
        'viva_ai_feedback': vivaAiFeedback.trim().isEmpty
            ? null
            : vivaAiFeedback.trim(),
    };
    try {
      final row = await _supabase
          .from('submissions')
          .update(v2Payload)
          .eq('id', id)
          .select(_selectWithViva)
          .single();
      return SubmissionModel.fromMap(row);
    } catch (error) {
      if (!_isMissingSchemaError(error)) rethrow;
      final row = await _supabase
          .from('submissions')
          .update(basePayload)
          .eq('id', id)
          .select(_selectLegacy)
          .single();
      return SubmissionModel.fromMap(row);
    }
  }

  Future<SubmissionModel> gradeSubmission(
    String id, {
    required double score,
    String? feedback,
    double? vivaScore,
  }) async {
    return update(
      id,
      score: score,
      feedback: feedback ?? '',
      vivaScore: vivaScore,
    );
  }

  Future<void> delete(String id) async {
    await _supabase.from('submissions').delete().eq('id', id);
  }
}
