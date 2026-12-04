import 'package:supabase_auth_ui/supabase_auth_ui.dart';

/// Model ánh xạ một dòng trong bảng `public.profiles`.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.avatarUrl,
    this.studentCode,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String email;
  final String fullName;

  /// `'student'`, `'lecturer'`, hoặc `'admin'`.
  final String role;
  final String? avatarUrl;

  /// Mã số sinh viên tự tăng (100001, 100002...) — chỉ có khi [role] là `'student'`.
  final int? studentCode;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isLecturer => role == 'lecturer' || role == 'admin';
  bool get isStudent => role == 'student';
  bool get isAdmin => role == 'admin';

  String get studentCodeText => studentCode?.toString() ?? 'Chưa cấp';

  String get roleLabel => switch (role) {
    'lecturer' => 'Giảng viên',
    'admin' => 'Quản trị viên',
    _ => 'Sinh viên',
  };

  /// Kiểm tra vai trò thực tế của tài khoản có khớp với vai trò đã chọn hay không.
  bool matchesRequestedRole(String requestedRole) {
    final normalized = requestedRole.trim().toLowerCase();
    if (normalized == 'lecturer') return isLecturer;
    if (normalized == 'student') return isStudent;
    return role == normalized;
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final normalizedRole = _normalizeRole(map['role']?.toString());
    return UserProfile(
      id: map['id']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      fullName: map['full_name']?.toString() ?? '',
      role: normalizedRole,
      avatarUrl: map['avatar_url']?.toString(),
      studentCode: _parseInt(map['student_code']),
      createdAt: _parseDateTime(map['created_at']),
      updatedAt: _parseDateTime(map['updated_at']),
    );
  }

  /// Tạo đối tượng [UserProfile] từ dòng bảng `public.profiles` hoặc dự phòng từ `auth.User`.
  factory UserProfile.fromData({
    required User? authUser,
    Map<String, dynamic>? row,
  }) {
    if (row != null) {
      return UserProfile.fromMap(row);
    }

    final email = authUser?.email ?? 'Chưa có';
    final meta = authUser?.userMetadata;
    final fullName =
        _firstNonEmpty([
          meta?['full_name']?.toString(),
          meta?['name']?.toString(),
          meta?['username']?.toString(),
          email.contains('@') ? email.split('@').first : email,
        ]) ??
        'Người dùng';
    final role = _normalizeRole(meta?['role']?.toString());

    return UserProfile(
      id: authUser?.id ?? '',
      email: email,
      fullName: fullName,
      role: role,
      avatarUrl: _firstNonEmpty([
        meta?['avatar_url']?.toString(),
        meta?['picture']?.toString(),
      ]),
      studentCode: _parseInt(meta?['student_code']),
    );
  }

  Map<String, dynamic> toInsertMap() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'role': role,
      if (avatarUrl != null && avatarUrl!.isNotEmpty) 'avatar_url': avatarUrl,
      if (role == 'student' && studentCode != null) 'student_code': studentCode,
    };
  }
}

String _normalizeRole(String? value) {
  final normalized = value?.trim().toLowerCase();
  if (normalized == 'lecturer' ||
      normalized == 'admin' ||
      normalized == 'student') {
    return normalized!;
  }
  return 'student';
}

String? _firstNonEmpty(List<String?> values) {
  for (final value in values) {
    if (value != null && value.trim().isNotEmpty) {
      return value.trim();
    }
  }
  return null;
}

int? _parseInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

DateTime? _parseDateTime(Object? value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

/// Kết quả khi tải hồ sơ người dùng đang đăng nhập.
class ProfileLoadResult {
  const ProfileLoadResult({
    required this.profile,
    this.fromDatabase = false,
    this.warning,
  });

  final UserProfile? profile;
  final bool fromDatabase;
  final String? warning;
}

/// Dịch vụ CRUD cho bảng `public.profiles`.
class ProfilesService {
  ProfilesService({this.client});

  final SupabaseClient? client;

  SupabaseClient get _supabase => client ?? Supabase.instance.client;

  Future<List<UserProfile>> getAll() async {
    final rows = await _supabase
        .from('profiles')
        .select()
        .order('created_at', ascending: false);
    return rows.map(UserProfile.fromMap).toList();
  }

  Future<UserProfile?> getById(String id) async {
    final row = await _supabase
        .from('profiles')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : UserProfile.fromMap(row);
  }

  Future<UserProfile?> getByStudentCode(String studentCode) async {
    final parsed = int.tryParse(studentCode.trim());
    if (parsed == null) return null;
    final row = await _supabase
        .from('profiles')
        .select()
        .eq('student_code', parsed)
        .eq('role', 'student')
        .maybeSingle();
    return row == null ? null : UserProfile.fromMap(row);
  }

  Future<List<UserProfile>> listByRole(String role) async {
    final rows = await _supabase
        .from('profiles')
        .select()
        .eq('role', role)
        .order('student_code', ascending: true)
        .order('full_name', ascending: true);
    return rows.map(UserProfile.fromMap).toList();
  }

  /// Tìm kiếm sinh viên theo MSSV, họ tên hoặc email (phục vụ giảng viên thêm vào lớp).
  Future<List<UserProfile>> searchStudents(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return listByRole('student');
    }

    final parsedCode = int.tryParse(trimmed);
    if (parsedCode != null) {
      final exact = await getByStudentCode(trimmed);
      if (exact != null) return [exact];
    }

    final allStudents = await listByRole('student');
    final lower = trimmed.toLowerCase();
    return allStudents.where((student) {
      return student.fullName.toLowerCase().contains(lower) ||
          student.email.toLowerCase().contains(lower) ||
          student.studentCodeText.contains(trimmed);
    }).toList();
  }

  Future<UserProfile> create(UserProfile profile) async {
    final row = await _supabase
        .from('profiles')
        .insert(profile.toInsertMap())
        .select()
        .single();
    return UserProfile.fromMap(row);
  }

  Future<UserProfile> update(
    String id, {
    String? fullName,
    String? avatarUrl,
    String? role,
  }) async {
    final payload = <String, dynamic>{
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      if (fullName != null) 'full_name': fullName.trim(),
      'avatar_url': ?avatarUrl,
      'role': ?role,
    };
    final row = await _supabase
        .from('profiles')
        .update(payload)
        .eq('id', id)
        .select()
        .single();
    return UserProfile.fromMap(row);
  }

  Future<void> delete(String id) async {
    await _supabase.from('profiles').delete().eq('id', id);
  }

  /// Kiểm tra tài khoản hiện tại đã có hồ sơ đăng ký trong `public.profiles` chưa
  /// (KHÔNG tự động tạo mới — dùng để chặn đăng nhập Google khi chưa đăng ký).
  Future<UserProfile?> getRegisteredProfileForCurrentUser() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return null;
    final row = await _supabase
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    return row == null ? null : UserProfile.fromMap(row);
  }

  /// Dọn dẹp tài khoản OAuth chưa đăng ký vừa sinh tự động khi người dùng
  /// bấm "Đăng nhập với Google" nhưng chưa từng đăng ký tài khoản.
  Future<void> abortUnregisteredOAuthSignIn() async {
    try {
      await _supabase.rpc('abort_unregistered_oauth_signin');
    } catch (_) {
      // Bỏ qua nếu RPC chưa được chạy trên Supabase SQL Editor.
    }
  }

  /// Gọi RPC `sync_initial_profile` để đảm bảo bản ghi `public.profiles` tồn tại
  /// và đồng bộ vai trò ban đầu (kể cả khi đăng ký bằng Google OAuth).
  Future<UserProfile?> syncInitialProfile({
    String? role,
    String? fullName,
  }) async {
    final response = await _supabase.rpc(
      'sync_initial_profile',
      params: {
        if (role != null && role.trim().isNotEmpty) 'p_role': role.trim(),
        if (fullName != null && fullName.trim().isNotEmpty)
          'p_full_name': fullName.trim(),
      },
    );
    if (response is Map<String, dynamic> &&
        response['success'] == true &&
        response['profile'] is Map<String, dynamic>) {
      return UserProfile.fromMap(response['profile'] as Map<String, dynamic>);
    }
    return null;
  }

  /// Tải hồ sơ người dùng hiện tại từ `public.profiles`.
  /// Nếu chưa có dòng trong `profiles` (hoặc vừa đăng ký), tự động đồng bộ qua RPC.
  Future<ProfileLoadResult> loadCurrentUserProfile({
    String? syncRoleIfNew,
    String? syncFullName,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      return const ProfileLoadResult(profile: null);
    }

    if (syncRoleIfNew != null && syncRoleIfNew.trim().isNotEmpty) {
      try {
        final synced = await syncInitialProfile(
          role: syncRoleIfNew,
          fullName: syncFullName,
        );
        if (synced != null) {
          return ProfileLoadResult(profile: synced, fromDatabase: true);
        }
      } catch (_) {
        // Nếu RPC chưa được cài trên SQL, tiếp tục đọc trực tiếp bảng profiles.
      }
    }

    try {
      final row = await _supabase
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (row != null) {
        var loaded = UserProfile.fromMap(row);
        final googleAvatar = _firstNonEmpty([
          user.userMetadata?['avatar_url']?.toString(),
          user.userMetadata?['picture']?.toString(),
        ]);
        if ((loaded.avatarUrl == null || loaded.avatarUrl!.trim().isEmpty) &&
            googleAvatar != null) {
          try {
            loaded = await update(user.id, avatarUrl: googleAvatar);
          } catch (_) {
            loaded = UserProfile(
              id: loaded.id,
              email: loaded.email,
              fullName: loaded.fullName,
              role: loaded.role,
              avatarUrl: googleAvatar,
              studentCode: loaded.studentCode,
              createdAt: loaded.createdAt,
              updatedAt: loaded.updatedAt,
            );
          }
        }
        return ProfileLoadResult(profile: loaded, fromDatabase: true);
      }

      // Dự phòng nếu trigger chưa kịp tạo profile cho tài khoản cũ.
      try {
        final synced = await syncInitialProfile(
          role: syncRoleIfNew ?? user.userMetadata?['role']?.toString(),
          fullName: syncFullName,
        );
        if (synced != null) {
          return ProfileLoadResult(profile: synced, fromDatabase: true);
        }
      } catch (_) {}

      return ProfileLoadResult(
        profile: UserProfile.fromData(authUser: user),
        fromDatabase: false,
        warning:
            'Chưa tìm thấy hồ sơ trong bảng public.profiles. Hãy chạy file SQL schema mới trong Supabase SQL Editor.',
      );
    } catch (error) {
      return ProfileLoadResult(
        profile: UserProfile.fromData(authUser: user),
        fromDatabase: false,
        warning: 'Không thể đọc bảng public.profiles: $error',
      );
    }
  }
}
