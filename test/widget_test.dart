import 'dart:convert';
import 'dart:io';

import 'package:demo_app/config/supabase_config.dart';
import 'package:demo_app/l10n/vi_supabase_auth_localizations.dart';
import 'package:demo_app/main.dart';
import 'package:demo_app/screen/auth_error_screen.dart';
import 'package:demo_app/screen/lecturer/lecturer_class_detail_screen.dart';
import 'package:demo_app/screen/lecturer/lecturer_home_screen.dart';
import 'package:demo_app/screen/student/student_practice_flow_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/courses_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:demo_app/utils/student_excel_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_auth_ui/supabase_auth_ui.dart';

class _InMemoryAsyncStorage extends GotrueAsyncStorage {
  final _store = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _store[key];

  @override
  Future<void> setItem({required String key, required String value}) async {
    _store[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _store.remove(key);
  }
}

const _studentId = '11111111-1111-1111-1111-111111111111';
const _lecturerId = '22222222-2222-2222-2222-222222222222';
const _classId = '33333333-3333-3333-3333-333333333333';
const _courseId = '44444444-4444-4444-4444-444444444444';
const _assignmentId = '55555555-5555-5555-5555-555555555555';
const _submissionId = '66666666-6666-6666-6666-666666666666';

const _fakeStudentUser = {
  'id': _studentId,
  'aud': 'authenticated',
  'role': 'authenticated',
  'email': 'tester@gmail.com',
  'app_metadata': {
    'provider': 'email',
    'providers': ['email'],
  },
  'user_metadata': {'full_name': 'Nguyen Van A', 'role': 'student'},
  'identities': [
    {
      'id': 'id-1',
      'user_id': _studentId,
      'identity_id': 'identity-1',
      'provider': 'email',
      'created_at': '2026-01-01T00:00:00.000Z',
      'updated_at': '2026-01-01T00:00:00.000Z',
    },
  ],
  'created_at': '2026-01-01T00:00:00.000Z',
  'is_anonymous': false,
};

final _fakeSession = {
  'access_token': 'fake-access-token',
  'token_type': 'bearer',
  'expires_in': 3600,
  'refresh_token': 'fake-refresh-token',
  'user': _fakeStudentUser,
};

class _MockSupabaseServer {
  final List<http.Request> requests = [];
  bool simulateUnregisteredProfile = false;

  http.Client get client => MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    final accept = request.headers['accept'] ?? '';
    final expectsSingle = accept.contains('application/vnd.pgrst.object+json');

    http.Response jsonResponse(Object payload) {
      return http.Response(
        jsonEncode(payload),
        200,
        request: request,
        headers: {'content-type': 'application/json'},
      );
    }

    if (path.endsWith('/recover') || path.endsWith('/otp')) {
      return jsonResponse({});
    }
    if (path.contains('/rest/v1/rpc/abort_unregistered_oauth_signin')) {
      return jsonResponse({'success': true});
    }
    if (path.contains('/rest/v1/rpc/sync_initial_profile')) {
      final body = request.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(request.body) as Map<String, dynamic>;
      final role = body['p_role']?.toString() ?? 'student';
      return jsonResponse({
        'success': true,
        'profile': {
          'id': _studentId,
          'email': 'tester@gmail.com',
          'full_name': 'Nguyen Van A',
          'role': role,
          'student_code': role == 'student' ? 100001 : null,
        },
      });
    }
    if (path.contains('/rest/v1/rpc/add_student_to_class_by_code')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final code = body['p_student_code']?.toString() ?? '';
      const validCodes = {'100001', '100050', '100047', '100022', '100036'};
      if (validCodes.contains(code)) {
        return jsonResponse({
          'success': true,
          'already_enrolled': false,
          'reactivated': false,
          'student': {
            'id': _studentId,
            'full_name': 'Nguyen Van A',
            'email': 'tester@gmail.com',
            'role': 'student',
            'student_code': int.parse(code),
          },
        });
      }
      return jsonResponse({'success': false, 'error': 'STUDENT_NOT_FOUND'});
    }
    if (path.contains('/rest/v1/profiles')) {
      if (simulateUnregisteredProfile) {
        if (expectsSingle) {
          return http.Response(
            jsonEncode({
              'code': 'PGRST116',
              'details': 'The result contains 0 rows',
              'message': 'JSON object requested, multiple (or no) rows returned',
            }),
            406,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        return jsonResponse([]);
      }
      final profileRow = {
        'id': _studentId,
        'email': 'tester@gmail.com',
        'full_name': 'Nguyen Van A',
        'role': 'student',
        'student_code': 100001,
      };
      return jsonResponse(expectsSingle ? profileRow : [profileRow]);
    }
    if (path.contains('/rest/v1/courses')) {
      final courseRow = {
        'id': _courseId,
        'course_code': 1,
        'name': 'Giai tich 1',
        'credits': 4,
      };
      return jsonResponse(expectsSingle ? courseRow : [courseRow]);
    }
    if (path.contains('/rest/v1/classes')) {
      final classRow = {
        'id': _classId,
        'class_code': 1,
        'course_id': _courseId,
        'lecturer_id': _lecturerId,
        'name': 'GT01 - Giai tich 1',
        'semester': '2026-1',
        'room': '302-G2',
        'status': 'active',
        'courses': {
          'id': _courseId,
          'course_code': 1,
          'name': 'Giai tich 1',
          'credits': 4,
        },
      };
      return jsonResponse(expectsSingle ? classRow : [classRow]);
    }
    if (path.contains('/rest/v1/class_students')) {
      final row = {
        'id': '77777777-7777-7777-7777-777777777777',
        'class_id': _classId,
        'student_id': _studentId,
        'added_by': _lecturerId,
        'status': 'active',
        'student': {
          'id': _studentId,
          'email': 'tester@gmail.com',
          'full_name': 'Nguyen Van A',
          'role': 'student',
          'student_code': 100001,
        },
        'classes': {
          'id': _classId,
          'class_code': 1,
          'lecturer_id': _lecturerId,
          'name': 'GT01 - Giai tich 1',
          'semester': '2026-1',
          'room': '302-G2',
          'status': 'active',
        },
      };
      return jsonResponse(expectsSingle ? row : [row]);
    }
    if (path.contains('/rest/v1/assignments')) {
      final row = {
        'id': _assignmentId,
        'assignment_code': 1,
        'class_id': _classId,
        'title': 'Bai tap Gioi han 1',
        'max_score': 10.0,
      };
      return jsonResponse(expectsSingle ? row : [row]);
    }
    if (path.contains('/rest/v1/submissions')) {
      final row = {
        'id': _submissionId,
        'assignment_id': _assignmentId,
        'student_id': _studentId,
        'content': 'Bai lam cua em',
        'score': 9.5,
      };
      return jsonResponse(expectsSingle ? row : [row]);
    }
    if (path.endsWith('/user') && request.method == 'GET') {
      return jsonResponse(_fakeStudentUser);
    }
    return jsonResponse(_fakeSession);
  });

  void reset() {
    requests.clear();
    simulateUnregisteredProfile = false;
  }
}

late _MockSupabaseServer _mockServer;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _mockServer = _MockSupabaseServer();
    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-publishable-key',
      debug: false,
      httpClient: _mockServer.client,
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: _InMemoryAsyncStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  });

  setUp(() async {
    _mockServer.reset();
    LearningHubStore.instance.reset();
    try {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  });

  testWidgets('landing screen enters Vietnamese sign-in portal with role selector', (
    tester,
  ) async {
    await tester.pumpWidget(const DemoApp());
    await tester.pumpAndSettle();

    expect(find.text('Methus'), findsOneWidget);
    expect(find.text('Ôn đúng chỗ hổng.'), findsOneWidget);
    expect(find.text('Bắt đầu'), findsOneWidget);
    expect(find.text('Thi thử'), findsOneWidget);
    expect(find.text('Tính năng chính'), findsOneWidget);
    expect(find.text('Đánh giá'), findsOneWidget);

    await tester.tap(find.text('Bắt đầu'));
    await tester.pumpAndSettle();

    expect(SupabaseConfig.isConfigured, isTrue);
    expect(find.textContaining('Chưa cấu hình'), findsNothing);
    // Ở tab Đăng nhập không hiển thị bộ chọn vai trò tài khoản.
    expect(find.text('Vai trò tài khoản'), findsNothing);
    expect(find.text('Đăng nhập'), findsWidgets);
    expect(find.text('Quên mật khẩu?'), findsOneWidget);
    expect(find.text('Tiếp tục với Google'), findsOneWidget);
    expect(
      find.textContaining('Lưu ý: Đăng nhập Google chỉ áp dụng'),
      findsOneWidget,
    );
  });

  testWidgets('blocks student from accessing lecturer route (/gv) with AuthErrorScreen', (
    tester,
  ) async {
    await Supabase.instance.client.auth.signInWithPassword(
      email: 'tester@gmail.com',
      password: 'secret123',
    );

    await tester.pumpWidget(const DemoApp(initialRouteOverride: '/gv'));
    await tester.pumpAndSettle();

    expect(find.byType(AuthErrorScreen), findsOneWidget);
    expect(find.text('Lỗi Xác thực / Sai quyền'), findsOneWidget);
    expect(find.text('Về Đăng nhập'), findsOneWidget);
  });

  testWidgets('blocks Google sign-in when Google account has not registered yet', (
    tester,
  ) async {
    _mockServer.simulateUnregisteredProfile = true;

    await tester.pumpWidget(const DemoApp(initialRouteOverride: '/dang-nhap'));
    await tester.pumpAndSettle();

    // Giả lập sự kiện đăng nhập Google OAuth cho tài khoản chưa từng đăng ký.
    await Supabase.instance.client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: 'fake-google-id-token',
    );
    await tester.pumpAndSettle();

    expect(
      _mockServer.requests.any(
        (r) =>
            r.url.path.contains('/rest/v1/rpc/abort_unregistered_oauth_signin'),
      ),
      isTrue,
    );
    expect(
      find.textContaining('Tài khoản Google này chưa được đăng ký'),
      findsWidgets,
    );
    expect(Supabase.instance.client.auth.currentSession, isNull);
  });

  testWidgets('allows sign up with student role and opens student dashboard with MSSV', (
    tester,
  ) async {
    await tester.pumpWidget(const DemoApp(initialRouteOverride: '/dang-nhap'));
    await tester.pumpAndSettle();

    final toggleBtn = find.byKey(const ValueKey('toggleSignInButton'));
    await tester.ensureVisible(toggleBtn);
    await tester.pumpAndSettle();
    await tester.tap(toggleBtn);
    await tester.pumpAndSettle();

    expect(find.text('Tạo tài khoản'), findsOneWidget);
    expect(find.text('Họ và tên'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('fullNameField')),
      'Nguyen Van A',
    );
    await tester.enterText(
      find.byKey(const ValueKey('emailField')),
      'tester@gmail.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('passwordField')),
      'secret123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirmPasswordField')),
      'secret123',
    );

    final signUpBtn = find.byKey(const ValueKey('primaryAuthSubmitButton'));
    await tester.ensureVisible(signUpBtn);
    await tester.pumpAndSettle();
    await tester.tap(signUpBtn);
    await tester.pumpAndSettle();

    expect(find.text('Sinh viên'), findsOneWidget);
    expect(find.text('Khảo sát nhanh (Lần đầu)'), findsOneWidget);

    await tester.tap(find.text('Bỏ qua'));
    await tester.pumpAndSettle();

    expect(find.text('100001'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('GT01 - Giai tich 1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('GT01 - Giai tich 1'), findsOneWidget);
  });

  testWidgets('supports OTP forgot-password flow inside the app', (
    tester,
  ) async {
    await tester.pumpWidget(const DemoApp(initialRouteOverride: '/dang-nhap'));
    await tester.pumpAndSettle();

    final loc = ViSupabaseAuthLocalizations();
    final forgotBtn = find.text(loc.forgotPassword);
    await tester.ensureVisible(forgotBtn);
    await tester.pumpAndSettle();
    await tester.tap(forgotBtn);
    await tester.pumpAndSettle();

    expect(find.text('Quên mật khẩu'), findsOneWidget);
    expect(find.text(loc.sendPasswordReset), findsOneWidget);
    expect(find.text('Tiếp tục với Google'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('emailField')),
      'tester@gmail.com',
    );
    final sendResetBtn = find.text(loc.sendPasswordReset);
    await tester.ensureVisible(sendResetBtn);
    await tester.pumpAndSettle();
    await tester.tap(sendResetBtn);
    await tester.pumpAndSettle();

    expect(find.text(loc.enterOtpCode), findsOneWidget);
    expect(find.text(loc.enterNewPassword), findsOneWidget);
    expect(find.text(loc.changePassword), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('otpField')),
      '123456',
    );
    await tester.enterText(
      find.byKey(const ValueKey('newPasswordField')),
      'newpass123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirmNewPasswordField')),
      'newpass123',
    );

    final changePwdBtn = find.text(loc.changePassword);
    await tester.ensureVisible(changePwdBtn);
    await tester.pumpAndSettle();
    await tester.tap(changePwdBtn);
    await tester.pumpAndSettle();

    expect(
      _mockServer.requests.any((r) => r.url.path.endsWith('/recover')),
      isTrue,
    );
    expect(
      _mockServer.requests.any((r) => r.url.path.endsWith('/verify')),
      isTrue,
    );
  });

  testWidgets('student F02 flow handles upload error, OCR warning gate, viva, and sync', (
    tester,
  ) async {
    const student = UserProfile(
      id: _studentId,
      email: 'tester@gmail.com',
      fullName: 'Nguyen Van A',
      role: 'student',
      studentCode: 100001,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: StudentPracticeFlowScreen(studentProfile: student),
      ),
    );
    await tester.pumpAndSettle();

    // Bước 2 -> Bước 3
    final startStep3 = find.text('Bắt đầu Bước 3: Làm bài & Tải ảnh OCR');
    await tester.ensureVisible(startStep3);
    await tester.tap(startStep3);
    await tester.pumpAndSettle();

    // Kiểm tra trạng thái Lỗi tải ảnh (Đỏ) -> Tải lại ảnh
    final simErrorBtn = find.text('Mô phỏng lỗi tải ảnh');
    await tester.ensureVisible(simErrorBtn);
    await tester.tap(simErrorBtn);
    await tester.pumpAndSettle();
    expect(find.text('LỖI TẢI ẢNH THẤT BẠI'), findsOneWidget);

    final retryBtn = find.text('Tải lại ảnh');
    await tester.ensureVisible(retryBtn);
    await tester.tap(retryBtn);
    await tester.pumpAndSettle();
    expect(find.text('LỖI TẢI ẢNH THẤT BẠI'), findsNothing);

    // Kiểm tra trạng thái Cảnh báo OCR (Cam/Vàng) -> Bắt buộc sang Bước 4
    final unclearBtn = find.text('Ảnh ký hiệu mờ (Cần sửa OCR)');
    await tester.ensureVisible(unclearBtn);
    await tester.tap(unclearBtn);
    await tester.pumpAndSettle();
    expect(find.text('CẢNH BÁO: Cần sửa bản đọc (OCR)'), findsOneWidget);

    final goStep4Btn = find.text('Chuyển sang Bước 4: Sửa bản gõ (Bắt buộc)');
    await tester.ensureVisible(goStep4Btn);
    await tester.tap(goStep4Btn);
    await tester.pumpAndSettle();

    // Bước 4: Xác nhận bản gõ mở khóa Bước 5 (Vấn đáp)
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    final unlockStep5 = find.text('Xác nhận & Mở khóa Bước 5 (Vấn đáp)');
    await tester.ensureVisible(unlockStep5);
    await tester.tap(unlockStep5);
    await tester.pumpAndSettle();

    // Bước 5 -> Bước 6 & Hậu xử lý đồng bộ
    expect(find.text('Bước 5: Vấn đáp kiểm tra hiểu bản chất'), findsOneWidget);
    final finishBtn = find.text('Nộp vấn đáp & Xem Kết quả (Bước 6)');
    await tester.ensureVisible(finishBtn);
    await tester.tap(finishBtn);
    await tester.pumpAndSettle();

    expect(find.text('Bước 6: Kết quả phiên Giải tích 1 (F02)'), findsOneWidget);
    expect(find.text('Hậu xử lý đồng bộ hoàn tất'), findsOneWidget);
  });

  testWidgets('lecturer screen adds student to class by auto-increment MSSV', (
    tester,
  ) async {
    const lecturer = UserProfile(
      id: _lecturerId,
      email: 'gv@gmail.com',
      fullName: 'Giang Vien A',
      role: 'lecturer',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LecturerHomeScreen(
          profile: lecturer,
          onSignOut: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LOP-001 - Giai tich 1'), findsOneWidget);

    await tester.tap(find.text('LOP-001 - Giai tich 1'));
    await tester.pumpAndSettle();

    expect(find.byType(LecturerClassDetailScreen), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    expect(find.text('Methus'), findsOneWidget);
    expect(find.text('LOP-001'), findsOneWidget);
    expect(find.textContaining('GT01 - Giai tich 1'), findsOneWidget);
    expect(find.text('Thêm sinh viên vào lớp bằng MSSV'), findsOneWidget);
    expect(find.text('Nhập danh sách lớp bằng mã số sinh viên'), findsOneWidget);
    expect(find.text('Tải file mẫu'), findsOneWidget);

    final sampleBytes = File('lib/assets/lecture_mssv.xlsx').readAsBytesSync();
    expect(
      parseStudentCodesFromXlsx(sampleBytes),
      equals(['100050', '100047', '100022', '100036']),
    );

    String? savedTemplateName;
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: LecturerClassDetailScreen(
          classModel: const ClassModel(
            id: _classId,
            classCode: 1,
            courseId: _courseId,
            lecturerId: _lecturerId,
            name: 'GT01 - Giai tich 1',
            semester: '2026-1',
            status: 'active',
          ),
          lecturerProfile: lecturer,
          onPickStudentExcelFile: () async =>
              (name: 'lecture_mssv.xlsx', bytes: sampleBytes),
          onSaveTemplateFile: (bytes, fileName) async {
            expect(bytes, isNotEmpty);
            savedTemplateName = fileName;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tải file mẫu'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(savedTemplateName, 'lecture_mssv.xlsx');

    await tester.tap(find.text('Nhập danh sách lớp bằng mã số sinh viên'));
    await tester.pumpAndSettle();

    final addRpcCalls = _mockServer.requests
        .where(
          (r) =>
              r.url.path.contains('/rest/v1/rpc/add_student_to_class_by_code'),
        )
        .toList();
    expect(addRpcCalls, hasLength(4));
    expect(
      find.textContaining('Nhập "lecture_mssv.xlsx" thành công: đã thêm 4 sinh viên.'),
      findsOneWidget,
    );
  });

  testWidgets('lecturer screen creates a class without controller dispose crash', (
    tester,
  ) async {
    const lecturer = UserProfile(
      id: _lecturerId,
      email: 'gv@gmail.com',
      fullName: 'Giang Vien A',
      role: 'lecturer',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LecturerHomeScreen(
          profile: lecturer,
          onSignOut: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tạo lớp'));
    await tester.pumpAndSettle();

    expect(find.text('Tạo lớp học mới'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tên lớp học'),
      'GT02 - Giai tich 2',
    );
    await tester.tap(find.text('Chọn học phần'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MH-001 - Giai tich 1').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Học kỳ'),
      '2026-2',
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Tạo lớp'));
    await tester.pumpAndSettle();

    expect(
      _mockServer.requests.any(
        (r) =>
            r.method == 'POST' && r.url.path.contains('/rest/v1/classes'),
      ),
      isTrue,
    );
    expect(find.text('Đã tạo lớp học mới.'), findsOneWidget);
  });

  testWidgets('lecturer Methus AppBar opens AccountSettingsScreen and saves name update', (
    tester,
  ) async {
    const lecturer = UserProfile(
      id: _lecturerId,
      email: 'gv@gmail.com',
      fullName: 'Trọng Ngữ Nguyễn',
      role: 'lecturer',
    );
    var profileRefreshed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: LecturerHomeScreen(
          profile: lecturer,
          onSignOut: () async {},
          onProfileUpdated: () async {
            profileRefreshed = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Methus'), findsOneWidget);
    expect(find.text('Giảng viên'), findsOneWidget);
    expect(find.text('Trọng Ngữ Nguyễn'), findsOneWidget);
    expect(find.text('Cài đặt'), findsOneWidget);

    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();

    expect(
      find.text('Ảnh đại diện được đồng bộ từ tài khoản Google.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('settingsFullNameField')),
      'Nguyễn Trọng Ngữ',
    );

    final saveBtn = find.byKey(const ValueKey('settingsSaveButton'));
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(profileRefreshed, isTrue);
    expect(
      _mockServer.requests.any(
        (r) =>
            r.method == 'PATCH' && r.url.path.contains('/rest/v1/profiles'),
      ),
      isTrue,
    );
  });

  test('all 6 CRUD services align with the 6-table auto-increment SQL schema', () async {
    await Supabase.instance.client.auth.signInWithPassword(
      email: 'tester@gmail.com',
      password: 'password123',
    );

    final profileResult = await ProfilesService().loadCurrentUserProfile();
    final courses = await CoursesService().getAll();
    final createdCourse = await CoursesService().create(
      name: 'Giai tich 1',
      credits: 4,
    );
    final classes = await ClassesService().getByLecturer(_lecturerId);
    final createdClass = await ClassesService().create(
      lecturerId: _lecturerId,
      name: 'GT01 - Giai tich 1',
      semester: '2026-1',
    );
    final students = await ClassStudentsService().getStudentsInClass(_classId);
    final addRes = await ClassStudentsService().addStudentByCode(
      classId: _classId,
      studentCode: '100001',
    );
    final assignments = await AssignmentsService().getByClass(_classId);
    final submissions = await SubmissionsService().getByAssignment(
      _assignmentId,
    );

    expect(profileResult.profile?.studentCode, 100001);
    expect(courses.single.courseCode, 1);
    expect(createdCourse.codeLabel, 'MH-001');
    expect(classes.single.classCode, 1);
    expect(createdClass.codeLabel, 'LOP-001');
    expect(students.single.student?.fullName, 'Nguyen Van A');
    expect(addRes.success, isTrue);
    expect(assignments.single.assignmentCode, 1);
    expect(assignments.single.codeLabel, 'BT-001');
    expect(submissions.single.score, 9.5);
  });
}
