import 'dart:convert';

import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/utils/interview_models.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

export 'package:demo_app/utils/interview_models.dart';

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
    this.interviewCompleted = false,
    this.interviewCompletedAt,
    this.interviewScore,
    this.interviewAiFeedback,
    this.interviewAnswers = const [],
    this.submittedAt,
    this.student,
  });

  final String id;
  final String assignmentId;
  final String studentId;
  final String? fileUrl;
  final String? content;
  final Object? quizAnswers;
  final double? autoScore;
  final String? submitReason;
  final double? score;
  final String? feedback;
  final bool interviewCompleted;
  final DateTime? interviewCompletedAt;
  final double? interviewScore;
  final String? interviewAiFeedback;
  final List<InterviewQuestionRecord> interviewAnswers;
  final DateTime? submittedAt;
  final UserProfile? student;

  bool get isGraded => score != null;

  factory SubmissionModel.fromMap(Map<String, dynamic> map) {
    final rawStudent = map['student'] ?? map['profiles'];
    final rawQuiz = map['quiz_answers'];
    final rawInterviewList = map['interview_answers'] ?? map['viva_answers'];
    final interviewAnswers = rawInterviewList is List
        ? (rawInterviewList
              .whereType<Map>()
              .map(
                (e) => InterviewQuestionRecord.fromMap(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
            ..sort((a, b) => a.number.compareTo(b.number)))
        : const <InterviewQuestionRecord>[];
    final rawCompletedAt =
        map['interview_completed_at'] ?? map['viva_completed_at'];
    final rawContent = map['content'];
    String? normalizedContent;
    if (rawContent is Map || rawContent is List) {
      normalizedContent = jsonEncode(rawContent);
    } else if (rawContent != null) {
      normalizedContent = rawContent.toString();
    }
    return SubmissionModel(
      id: map['id']?.toString() ?? '',
      assignmentId: map['assignment_id']?.toString() ?? '',
      studentId: map['student_id']?.toString() ?? '',
      fileUrl: map['file_url']?.toString(),
      content: normalizedContent,
      quizAnswers: rawQuiz is List
          ? rawQuiz
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
          : rawQuiz is Map
          ? Map<String, dynamic>.from(rawQuiz)
          : null,
      autoScore: (map['auto_score'] as num?)?.toDouble(),
      submitReason: map['submit_reason']?.toString(),
      score: (map['score'] as num?)?.toDouble(),
      feedback: map['feedback']?.toString(),
      interviewCompleted:
          map['interview_completed'] == true || map['viva_completed'] == true,
      interviewCompletedAt: rawCompletedAt == null
          ? null
          : DateTime.tryParse(rawCompletedAt.toString())?.toLocal(),
      interviewScore:
          ((map['interview_score'] ?? map['viva_score']) as num?)?.toDouble(),
      interviewAiFeedback:
          (map['interview_ai_feedback'] ?? map['viva_ai_feedback'])?.toString(),
      interviewAnswers: interviewAnswers,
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

  static const _selectWithInterview =
      '*, student:profiles!student_id(*), interview_answers(*)';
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
          .select(_selectWithInterview)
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
          .select(_selectWithInterview)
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
          .select(_selectWithInterview)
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
          .select(_selectWithInterview)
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
          .select(_selectWithInterview)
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
          .select('*, interview_answers(*)')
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

  static Object? _serializeContentForDb(String? content) {
    if (content == null) return null;
    final trimmed = content.trim();
    if (trimmed.isEmpty) return null;
    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
        (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        return jsonDecode(trimmed);
      } catch (_) {}
    }
    return {'text': trimmed};
  }

  Future<SubmissionModel> create({
    required String assignmentId,
    required String studentId,
    String? fileUrl,
    String? content,
    Object? quizAnswers,
    double? autoScore,
    String? submitReason,
  }) async {
    final serializedContent = _serializeContentForDb(content);
    final basePayload = <String, dynamic>{
      'assignment_id': assignmentId,
      'student_id': studentId,
      if (fileUrl != null && fileUrl.trim().isNotEmpty)
        'file_url': fileUrl.trim(),
      'content': ?serializedContent,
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
            'content': _serializeContentForDb(content),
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
    Object? quizAnswers,
    double? autoScore,
    String? submitReason,
    bool? interviewCompleted,
    DateTime? interviewCompletedAt,
    double? interviewScore,
    String? interviewAiFeedback,
  }) async {
    final basePayload = <String, dynamic>{
      if (fileUrl != null)
        'file_url': fileUrl.trim().isEmpty ? null : fileUrl.trim(),
      if (content != null) 'content': _serializeContentForDb(content),
      'score': ?score,
      if (feedback != null)
        'feedback': feedback.trim().isEmpty ? null : feedback.trim(),
    };
    final v2Payload = <String, dynamic>{
      ...basePayload,
      'quiz_answers': ?quizAnswers,
      'auto_score': ?autoScore,
      'submit_reason': ?submitReason,
      'interview_completed': ?interviewCompleted,
      if (interviewCompletedAt != null)
        'interview_completed_at': interviewCompletedAt.toUtc().toIso8601String(),
      'interview_score': ?interviewScore,
      if (interviewAiFeedback != null)
        'interview_ai_feedback': interviewAiFeedback.trim().isEmpty
            ? null
            : interviewAiFeedback.trim(),
    };
    try {
      final row = await _supabase
          .from('submissions')
          .update(v2Payload)
          .eq('id', id)
          .select(_selectWithInterview)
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
    double? interviewScore,
  }) async {
    return update(
      id,
      score: score,
      feedback: feedback ?? '',
      interviewScore: interviewScore,
    );
  }

  Future<void> delete(String id) async {
    await _supabase.from('submissions').delete().eq('id', id);
  }
}
