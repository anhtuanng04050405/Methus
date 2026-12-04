import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Model ánh xạ một dòng trong bảng `public.class_students`.
class ClassStudentModel {
  const ClassStudentModel({
    required this.id,
    required this.classId,
    required this.studentId,
    required this.status,
    this.addedBy,
    this.enrolledAt,
    this.student,
    this.classInfo,
  });

  final String id;
  final String classId;
  final String studentId;
  final String? addedBy;

  /// `'active'`, `'removed'`, hoặc `'dropped'`.
  final String status;
  final DateTime? enrolledAt;
  final UserProfile? student;
  final ClassModel? classInfo;

  bool get isActive => status == 'active';

  factory ClassStudentModel.fromMap(Map<String, dynamic> map) {
    final rawStudent = map['student'] ?? map['profiles'];
    final rawClass = map['classes'];
    return ClassStudentModel(
      id: map['id']?.toString() ?? '',
      classId: map['class_id']?.toString() ?? '',
      studentId: map['student_id']?.toString() ?? '',
      addedBy: map['added_by']?.toString(),
      status: map['status']?.toString() ?? 'active',
      enrolledAt: map['enrolled_at'] == null
          ? null
          : DateTime.tryParse(map['enrolled_at'].toString()),
      student: rawStudent is Map<String, dynamic>
          ? UserProfile.fromMap(rawStudent)
          : null,
      classInfo: rawClass is Map<String, dynamic>
          ? ClassModel.fromMap(rawClass)
          : null,
    );
  }
}

/// Kết quả gọi RPC `public.add_student_to_class_by_code`.
class AddStudentByCodeResult {
  const AddStudentByCodeResult({
    required this.success,
    this.alreadyEnrolled = false,
    this.reactivated = false,
    this.errorCode,
    this.errorMessage,
    this.student,
  });

  final bool success;
  final bool alreadyEnrolled;
  final bool reactivated;
  final String? errorCode;
  final String? errorMessage;
  final UserProfile? student;
}

/// Dịch vụ CRUD + RPC cho bảng `public.class_students`.
class ClassStudentsService {
  ClassStudentsService({this.client});

  final SupabaseClient? client;

  SupabaseClient get _supabase => client ?? Supabase.instance.client;

  Future<List<ClassStudentModel>> getAll() async {
    final rows = await _supabase
        .from('class_students')
        .select('*, student:profiles!student_id(*), classes(*, courses(*))')
        .order('enrolled_at', ascending: false);
    return rows.map(ClassStudentModel.fromMap).toList();
  }

  Future<ClassStudentModel?> getById(String id) async {
    final row = await _supabase
        .from('class_students')
        .select('*, student:profiles!student_id(*), classes(*, courses(*))')
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : ClassStudentModel.fromMap(row);
  }

  Future<List<ClassStudentModel>> getStudentsInClass(
    String classId, {
    String? status = 'active',
  }) async {
    final baseQuery = _supabase
        .from('class_students')
        .select('*, student:profiles!student_id(*)')
        .eq('class_id', classId);
    final rows = status == null
        ? await baseQuery.order('enrolled_at', ascending: false)
        : await baseQuery
              .eq('status', status)
              .order('enrolled_at', ascending: false);
    return rows.map(ClassStudentModel.fromMap).toList();
  }

  Future<List<ClassStudentModel>> getStudentsByClasses(
    List<String> classIds, {
    String status = 'active',
  }) async {
    if (classIds.isEmpty) return [];
    final rows = await _supabase
        .from('class_students')
        .select('*, student:profiles!student_id(*)')
        .inFilter('class_id', classIds)
        .eq('status', status)
        .order('enrolled_at', ascending: false);
    return rows.map(ClassStudentModel.fromMap).toList();
  }

  Future<List<ClassStudentModel>> getClassesForStudent(
    String studentId, {
    String status = 'active',
  }) async {
    final rows = await _supabase
        .from('class_students')
        .select('*, classes(*, courses(*))')
        .eq('student_id', studentId)
        .eq('status', status)
        .order('enrolled_at', ascending: false);
    return rows.map(ClassStudentModel.fromMap).toList();
  }

  /// Gọi RPC `add_student_to_class_by_code` để giảng viên thêm sinh viên vào lớp bằng MSSV.
  Future<AddStudentByCodeResult> addStudentByCode({
    required String classId,
    required String studentCode,
  }) async {
    final cleanCode = studentCode.trim();
    final response = await _supabase.rpc(
      'add_student_to_class_by_code',
      params: {'p_class_id': classId, 'p_student_code': cleanCode},
    );

    if (response is! Map<String, dynamic>) {
      return const AddStudentByCodeResult(
        success: false,
        errorMessage: 'Phản hồi không hợp lệ từ máy chủ.',
      );
    }

    final success = response['success'] == true;
    if (success) {
      final rawStudent = response['student'];
      UserProfile? student;
      if (rawStudent is Map<String, dynamic>) {
        student = UserProfile.fromMap({'role': 'student', ...rawStudent});
      }
      return AddStudentByCodeResult(
        success: true,
        alreadyEnrolled: response['already_enrolled'] == true,
        reactivated: response['reactivated'] == true,
        student: student,
      );
    }

    final errorCode = response['error']?.toString();
    final message = switch (errorCode) {
      'UNAUTHENTICATED' => 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
      'UNAUTHORIZED_LECTURER' =>
        'Bạn không phải giảng viên phụ trách lớp học này.',
      'INVALID_STUDENT_CODE' => 'MSSV không hợp lệ. Vui lòng chỉ nhập chữ số.',
      'STUDENT_NOT_FOUND' =>
        'Không tìm thấy tài khoản sinh viên có MSSV "$cleanCode".',
      _ => errorCode ?? 'Không thể thêm sinh viên vào lớp.',
    };
    return AddStudentByCodeResult(
      success: false,
      errorCode: errorCode,
      errorMessage: message,
    );
  }

  /// Ghi danh trực tiếp (hoặc kích hoạt lại) sinh viên đã chọn vào lớp học.
  Future<ClassStudentModel> enrollStudent({
    required String classId,
    required String studentId,
    String? addedBy,
  }) async {
    final row = await _supabase
        .from('class_students')
        .upsert(
          {
            'class_id': classId,
            'student_id': studentId,
            'added_by': ?addedBy,
            'status': 'active',
            'enrolled_at': DateTime.now().toUtc().toIso8601String(),
          },
          onConflict: 'class_id,student_id',
        )
        .select('*, student:profiles!student_id(*)')
        .single();
    return ClassStudentModel.fromMap(row);
  }

  Future<ClassStudentModel> create({
    required String classId,
    required String studentId,
    String? addedBy,
    String status = 'active',
  }) async {
    final row = await _supabase
        .from('class_students')
        .insert({
          'class_id': classId,
          'student_id': studentId,
          'added_by': ?addedBy,
          'status': status,
        })
        .select('*, student:profiles!student_id(*)')
        .single();
    return ClassStudentModel.fromMap(row);
  }

  Future<ClassStudentModel> updateStatus(
    String id, {
    required String status,
  }) async {
    final row = await _supabase
        .from('class_students')
        .update({'status': status})
        .eq('id', id)
        .select('*, student:profiles!student_id(*)')
        .single();
    return ClassStudentModel.fromMap(row);
  }

  Future<void> delete(String id) async {
    await _supabase.from('class_students').delete().eq('id', id);
  }
}
