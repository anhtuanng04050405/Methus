import 'package:demo_app/services/profiles_service.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Model ánh xạ một dòng trong bảng `public.submissions`.
class SubmissionModel {
  const SubmissionModel({
    required this.id,
    required this.assignmentId,
    required this.studentId,
    this.fileUrl,
    this.content,
    this.score,
    this.feedback,
    this.submittedAt,
    this.student,
  });

  final String id;
  final String assignmentId;
  final String studentId;
  final String? fileUrl;
  final String? content;
  final double? score;
  final String? feedback;
  final DateTime? submittedAt;
  final UserProfile? student;

  bool get isGraded => score != null;

  factory SubmissionModel.fromMap(Map<String, dynamic> map) {
    final rawStudent = map['student'] ?? map['profiles'];
    return SubmissionModel(
      id: map['id']?.toString() ?? '',
      assignmentId: map['assignment_id']?.toString() ?? '',
      studentId: map['student_id']?.toString() ?? '',
      fileUrl: map['file_url']?.toString(),
      content: map['content']?.toString(),
      score: (map['score'] as num?)?.toDouble(),
      feedback: map['feedback']?.toString(),
      submittedAt: map['submitted_at'] == null
          ? null
          : DateTime.tryParse(map['submitted_at'].toString()),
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

  Future<List<SubmissionModel>> getAll() async {
    final rows = await _supabase
        .from('submissions')
        .select('*, student:profiles!student_id(*)')
        .order('submitted_at', ascending: false);
    return rows.map(SubmissionModel.fromMap).toList();
  }

  Future<SubmissionModel?> getById(String id) async {
    final row = await _supabase
        .from('submissions')
        .select('*, student:profiles!student_id(*)')
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : SubmissionModel.fromMap(row);
  }

  Future<List<SubmissionModel>> getByAssignment(String assignmentId) async {
    final rows = await _supabase
        .from('submissions')
        .select('*, student:profiles!student_id(*)')
        .eq('assignment_id', assignmentId)
        .order('submitted_at', ascending: false);
    return rows.map(SubmissionModel.fromMap).toList();
  }

  Future<List<SubmissionModel>> getByAssignments(
    List<String> assignmentIds,
  ) async {
    if (assignmentIds.isEmpty) return [];
    final rows = await _supabase
        .from('submissions')
        .select('*, student:profiles!student_id(*)')
        .inFilter('assignment_id', assignmentIds)
        .order('submitted_at', ascending: false);
    return rows.map(SubmissionModel.fromMap).toList();
  }

  Future<SubmissionModel?> getByAssignmentAndStudent({
    required String assignmentId,
    required String studentId,
  }) async {
    final row = await _supabase
        .from('submissions')
        .select('*, student:profiles!student_id(*)')
        .eq('assignment_id', assignmentId)
        .eq('student_id', studentId)
        .maybeSingle();
    return row == null ? null : SubmissionModel.fromMap(row);
  }

  Future<List<SubmissionModel>> getByStudent(String studentId) async {
    final rows = await _supabase
        .from('submissions')
        .select()
        .eq('student_id', studentId)
        .order('submitted_at', ascending: false);
    return rows.map(SubmissionModel.fromMap).toList();
  }

  Future<SubmissionModel> create({
    required String assignmentId,
    required String studentId,
    String? fileUrl,
    String? content,
  }) async {
    final row = await _supabase
        .from('submissions')
        .insert({
          'assignment_id': assignmentId,
          'student_id': studentId,
          if (fileUrl != null && fileUrl.trim().isNotEmpty)
            'file_url': fileUrl.trim(),
          if (content != null && content.trim().isNotEmpty)
            'content': content.trim(),
        })
        .select()
        .single();
    return SubmissionModel.fromMap(row);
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
  }) async {
    final payload = <String, dynamic>{
      if (fileUrl != null)
        'file_url': fileUrl.trim().isEmpty ? null : fileUrl.trim(),
      if (content != null)
        'content': content.trim().isEmpty ? null : content.trim(),
      'score': ?score,
      if (feedback != null)
        'feedback': feedback.trim().isEmpty ? null : feedback.trim(),
    };
    final row = await _supabase
        .from('submissions')
        .update(payload)
        .eq('id', id)
        .select('*, student:profiles!student_id(*)')
        .single();
    return SubmissionModel.fromMap(row);
  }

  Future<SubmissionModel> gradeSubmission(
    String id, {
    required double score,
    String? feedback,
  }) async {
    return update(id, score: score, feedback: feedback ?? '');
  }

  Future<void> delete(String id) async {
    await _supabase.from('submissions').delete().eq('id', id);
  }
}
