import 'dart:convert';
import 'dart:io';

import 'package:demo_app/l10n/vi_supabase_auth_localizations.dart';
import 'package:demo_app/main.dart';
import 'package:demo_app/screen/account_settings_screen.dart';
import 'package:demo_app/screen/auth_error_screen.dart';
import 'package:demo_app/screen/methus_floating_nav_bar.dart';
import 'package:demo_app/screen/lecturer/assignment_detail/lecturer_interview_review_screen.dart';
import 'package:demo_app/screen/lecturer/lecturer_assignment_detail_screen.dart';
import 'package:demo_app/screen/lecturer/lecturer_class_detail_screen.dart';
import 'package:demo_app/screen/lecturer/lecturer_home_screen.dart';
import 'package:demo_app/screen/student/exam/student_exam_interview_screen.dart';
import 'package:demo_app/screen/student/exam/student_exam_result_screen.dart';
import 'package:demo_app/screen/student/exam/student_exam_taking_screen.dart';
import 'package:demo_app/screen/student/exam/student_interview_review_screen.dart';
import 'package:demo_app/screen/student/student_class_detail_screen.dart';
import 'package:demo_app/screen/student/student_home_screen.dart';
import 'package:demo_app/screen/student/student_practice_flow_screen.dart';
import 'package:demo_app/screen/student/student_wrong_questions_screen.dart';
import 'package:demo_app/screen/student/wrong_questions/student_assignment_wrong_questions_screen.dart';
import 'package:demo_app/screen/student/wrong_questions/student_class_wrong_assignments_screen.dart';
import 'package:demo_app/services/assignments_service.dart';
import 'package:demo_app/services/class_students_service.dart';
import 'package:demo_app/services/classes_service.dart';
import 'package:demo_app/services/courses_service.dart';
import 'package:demo_app/services/interview_answers_service.dart';
import 'package:demo_app/services/profiles_service.dart';
import 'package:demo_app/services/submissions_service.dart';
import 'package:demo_app/utils/exam_session_docx_parser.dart';
import 'package:demo_app/utils/learning_hub_store.dart';
import 'package:demo_app/utils/student_excel_parser.dart';
import 'package:demo_app/widgets/latex_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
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
    if (path.contains('/rest/v1/interview_answers')) {
      return jsonResponse(expectsSingle ? <String, dynamic>{} : <Object>[]);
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
    expect(find.text('Khảo sát nhanh (Lần đầu)'), findsNothing);
    expect(find.text('Tiến độ học tập'), findsOneWidget);

    expect(find.text('100001'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Tên lớp: GT01 - Giai tich 1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Tên lớp: GT01 - Giai tich 1'), findsOneWidget);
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

  testWidgets(
    'lecturer assignment detail screen imports cauhoi_mau.docx and views student submission',
    (tester) async {
      final docxBytes = File('lib/assets/cauhoi_mau.docx').readAsBytesSync();
      final parsedQuestions = parseQuestionsFromDocx(docxBytes);
      expect(parsedQuestions, hasLength(3));
      expect(parsedQuestions[0].correctLabel, 'C');
      expect(parsedQuestions[1].correctLabel, 'A');
      expect(parsedQuestions[2].type, ExamQuestionType.trueFalse);
      expect(parsedQuestions[2].options, hasLength(5));
      expect(parsedQuestions[2].options[0].isCorrect, isTrue);
      expect(parsedQuestions[2].options[1].isCorrect, isTrue);
      expect(parsedQuestions[2].options[2].isCorrect, isFalse);

      String? savedDocxTemplate;
      await tester.pumpWidget(
        MaterialApp(
          home: LecturerAssignmentDetailScreen(
            assignment: const AssignmentModel(
              id: _assignmentId,
              assignmentCode: 1,
              classId: _classId,
              title: 'Đề ôn Giải tích 1',
              maxScore: 10,
            ),
            onPickDocxFile: () async =>
                (name: 'cauhoi_mau.docx', bytes: docxBytes),
            onSaveDocxTemplate: (bytes, fileName) async {
              expect(bytes, isNotEmpty);
              savedDocxTemplate = fileName;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kíp thi'), findsOneWidget);
      expect(find.textContaining('Bài nộp của học sinh'), findsOneWidget);
      expect(find.text('Phân tích AI'), findsOneWidget);
      expect(find.text('Thời gian mở kíp thi'), findsOneWidget);

      await tester.ensureVisible(find.text('Tải file mẫu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tải file mẫu'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(savedDocxTemplate, 'cauhoi_mau.docx');

      await tester.ensureVisible(
        find.text('Nhập đề trắc nghiệm từ file Word'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nhập đề trắc nghiệm từ file Word'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Danh sách câu hỏi (3)'));
      expect(find.text('Danh sách câu hỏi (3)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Đúng / Sai'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Đúng / Sai'), findsOneWidget);
      expect(
        _mockServer.requests.any(
          (r) =>
              r.method == 'PATCH' &&
              r.url.path.contains('/rest/v1/assignments'),
        ),
        isTrue,
      );

      await tester.tap(find.textContaining('Bài nộp của học sinh'));
      await tester.pumpAndSettle();

      expect(find.text('Xem bài làm'), findsOneWidget);
      await tester.tap(find.text('Xem bài làm'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Bai lam cua em'), findsWidgets);

      // Đóng sheet và kiểm tra tab Phân tích AI
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Phân tích AI'));
      await tester.pumpAndSettle();

      expect(
        find.text('Phân tích bài làm của học sinh bằng AI'),
        findsOneWidget,
      );
      expect(find.text('Đang phát triển'), findsOneWidget);

      // Kiểm tra nhấn "Lưu thời gian kíp thi" khi có route cha sẽ tự back ra ngoài
      final now = DateTime.now();
      final testCfg = AssignmentExamConfig(
        openAt: now.subtract(const Duration(minutes: 10)),
        closeAt: now.add(const Duration(minutes: 50)),
        durationMinutes: 45,
      );
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LecturerAssignmentDetailScreen(
                        assignment: AssignmentModel(
                          id: _assignmentId,
                          assignmentCode: 1,
                          classId: _classId,
                          title: 'Đề kiểm tra',
                          description: testCfg.encodeDescription(),
                          maxScore: 10,
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Mở kíp thi'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mở kíp thi'));
      await tester.pumpAndSettle();
      expect(find.byType(LecturerAssignmentDetailScreen), findsOneWidget);

      await tester.ensureVisible(find.textContaining('Lưu thời gian kíp thi'));
      await tester.tap(find.textContaining('Lưu thời gian kíp thi'));
      await tester.pumpAndSettle();
      expect(find.byType(LecturerAssignmentDetailScreen), findsNothing);
      expect(find.text('Mở kíp thi'), findsOneWidget);
    },
  );

  testWidgets(
    'student exam enforces window, single attempt, auto-grading, review, and auto-submit on timeout',
    (tester) async {
      final docxBytes = File('lib/assets/cauhoi_mau.docx').readAsBytesSync();
      final questions = parseQuestionsFromDocx(docxBytes).take(2).toList();
      final now = DateTime.now();

      final closedConfig = AssignmentExamConfig(
        openAt: now.subtract(const Duration(hours: 3)),
        closeAt: now.subtract(const Duration(hours: 1)),
        durationMinutes: 30,
        questions: questions,
      );
      final openConfig = AssignmentExamConfig(
        openAt: now.subtract(const Duration(minutes: 15)),
        closeAt: now.add(const Duration(hours: 1)),
        durationMinutes: 30,
        questions: questions,
      );

      final fakeAssignments = _FakeAssignmentsService([
        AssignmentModel(
          id: 'closed-exam',
          assignmentCode: 1,
          classId: _classId,
          title: 'Đề đã đóng',
          description: closedConfig.encodeDescription(),
          questionsJson: questions.map((q) => q.toMap()).toList(),
          maxScore: 10,
        ),
        AssignmentModel(
          id: 'open-exam',
          assignmentCode: 2,
          classId: _classId,
          title: 'Đề đang mở',
          description: openConfig.encodeDescription(),
          questionsJson: questions.map((q) => q.toMap()).toList(),
          maxScore: 10,
        ),
      ]);
      final fakeSubmissions = _FakeSubmissionsService();

      const student = UserProfile(
        id: _studentId,
        email: 'sv@gmail.com',
        fullName: 'Nguyen Van A',
        role: 'student',
        studentCode: 100001,
      );
      const cls = ClassModel(
        id: _classId,
        classCode: 1,
        lecturerId: _lecturerId,
        name: 'IT1',
        semester: '20261',
        status: 'active',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StudentClassDetailScreen(
            classModel: cls,
            studentProfile: student,
            assignmentsService: fakeAssignments,
            submissionsService: fakeSubmissions,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Kíp đã đóng -> nút Làm bài đầu tiên bị vô hiệu hoá; kíp đang mở -> nút thứ 2 bật.
      final startButtons = tester
          .widgetList<FilledButton>(
            find.widgetWithText(FilledButton, 'Làm bài'),
          )
          .toList();
      expect(startButtons, hasLength(2));
      expect(startButtons[0].onPressed, isNull);
      expect(startButtons[1].onPressed, isNotNull);

      // Nhấn Làm bài ở kíp đang mở -> hiện dialog xác nhận thông tin thí sinh & kíp thi.
      await tester.tap(find.widgetWithText(FilledButton, 'Làm bài').at(1));
      await tester.pumpAndSettle();
      expect(find.text('Xác nhận vào làm bài thi'), findsOneWidget);
      expect(find.text('Thông tin thí sinh'), findsOneWidget);
      expect(find.text('Thông tin kíp thi'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Xác nhận'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Xác nhận'));
      await tester.pumpAndSettle();
      expect(find.byType(StudentExamTakingScreen), findsOneWidget);

      // Không có nút back trên AppBar và bấm nút Back điện thoại sẽ cảnh báo, không cho thoát trang.
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      final takingCtx = tester.element(find.byType(StudentExamTakingScreen));
      await Navigator.of(takingCtx).maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Cảnh báo rời khỏi bài thi'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dismissBackWarningButton')));
      await tester.pumpAndSettle();
      expect(find.byType(StudentExamTakingScreen), findsOneWidget);

      // Chọn đúng Câu 1 (C) và sai Câu 2 (B) -> điểm tự động 5.0 / 10.0.
      await tester.tap(find.text('C. Phương án 3').first);
      await tester.pump();
      await tester.tap(find.text('B. Phương án 2').last);
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('submitExamButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Nộp bài').last);
      await tester.pumpAndSettle();

      // Tự động chuyển sang trang Vấn đáp AI và bắt buộc hoàn thành (không có nút back, không thể pop).
      expect(find.byType(StudentExamInterviewScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('completeInterviewButton')), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);

      final interviewCtx = tester.element(find.byType(StudentExamInterviewScreen));
      await Navigator.of(interviewCtx).maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(StudentExamInterviewScreen), findsOneWidget);
      ScaffoldMessenger.of(interviewCtx).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      // Bấm nút "Hoàn thành" để thoát ra & mở khoá điểm.
      final completeBtn = find.byKey(const ValueKey('completeInterviewButton'));
      await tester.ensureVisible(completeBtn);
      await tester.pumpAndSettle();
      await tester.tap(completeBtn);
      await tester.pumpAndSettle();

      // Quay lại danh sách -> trạng thái "Đã hoàn thành", hiện điểm 5.0/10.0 và nút "Xem bài làm".
      expect(find.textContaining('Đã hoàn thành'), findsOneWidget);
      expect(find.textContaining('5.0/10.0'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Xem bài làm'), findsOneWidget);
      expect(
        tester
            .widgetList<FilledButton>(
              find.widgetWithText(FilledButton, 'Làm bài'),
            )
            .single
            .onPressed,
        isNull,
      );

      // Nhấn "Xem bài làm" -> xem chi tiết điểm và từng câu đã chọn.
      await tester.tap(find.widgetWithText(OutlinedButton, 'Xem bài làm'));
      await tester.pumpAndSettle();
      expect(find.byType(StudentExamResultScreen), findsOneWidget);
      expect(find.text('5.0 / 10.0'), findsOneWidget);
      expect(find.text('Đúng 1/2 câu'), findsOneWidget);

      // Kiểm tra tự động thu bài khi hết giờ.
      final timeoutSubmissions = _FakeSubmissionsService();
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: StudentExamTakingScreen(
            assignment: const AssignmentModel(
              id: 'timeout-exam',
              assignmentCode: 3,
              classId: _classId,
              title: 'Đề tự thu bài',
              maxScore: 10,
            ),
            examConfig: openConfig,
            studentProfile: student,
            submissionsService: timeoutSubmissions,
            overrideDurationForTest: const Duration(seconds: 2),
          ),
        ),
      );
      await tester.pump();

      // Chọn cả 2 đáp án đúng (C và A), sau đó chờ hết 2 giây.
      await tester.tap(find.text('C. Phương án 3').first);
      await tester.pump();
      await tester.tap(find.text('A. Phương án 1').last);
      await tester.pump();

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.byType(StudentExamInterviewScreen), findsOneWidget);
      expect(
        find.textContaining('hệ thống đã tự động thu bài'),
        findsOneWidget,
      );
      final savedTimeout = await timeoutSubmissions.getByAssignmentAndStudent(
        assignmentId: 'timeout-exam',
        studentId: _studentId,
      );
      expect(
        resolveSubmissionScore(savedTimeout!, openConfig, maxScore: 10),
        10.0,
      );

      // Kiểm tra chế độ phát hiện thoát màn hình (ẩn app / chuyển ứng dụng -> nộp & chấm luôn).
      final leaveScreenSubmissions = _FakeSubmissionsService();
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: StudentExamTakingScreen(
            assignment: const AssignmentModel(
              id: 'leave-screen-exam',
              assignmentCode: 4,
              classId: _classId,
              title: 'Đề chống thoát màn hình',
              maxScore: 10,
            ),
            examConfig: openConfig,
            studentProfile: student,
            submissionsService: leaveScreenSubmissions,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('C. Phương án 3').first);
      await tester.pump();

      // Mô phỏng học sinh bấm Home / chuyển ứng dụng khác rồi quay lại app.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.byType(StudentExamInterviewScreen), findsOneWidget);
      expect(
        find.textContaining('Phát hiện thoát màn hình làm bài'),
        findsOneWidget,
      );
      final savedLeave = await leaveScreenSubmissions.getByAssignmentAndStudent(
        assignmentId: 'leave-screen-exam',
        studentId: _studentId,
      );
      expect(
        resolveSubmissionScore(savedLeave!, openConfig, maxScore: 10),
        5.0,
      );
    },
  );

  testWidgets(
    'student wrong questions flow navigates Class -> Assignments -> Wrong Questions only',
    (tester) async {
      const student = UserProfile(
        id: _studentId,
        email: 'tester@gmail.com',
        fullName: 'Nguyen Van A',
        role: 'student',
        studentCode: 100001,
      );
      final classModel = ClassModel(
        id: _classId,
        classCode: 1,
        courseId: _courseId,
        lecturerId: _lecturerId,
        name: 'IT1',
        semester: '20261',
        room: 'D3-301',
        status: 'active',
        course: const CourseModel(
          id: _courseId,
          courseCode: 1,
          name: 'Giải tích 1',
          credits: 4,
        ),
      );
      final enrollment = ClassStudentModel(
        id: 'enr-1',
        classId: _classId,
        studentId: _studentId,
        status: 'active',
        classInfo: classModel,
      );

      final now = DateTime.now();
      final examConfig = AssignmentExamConfig(
        openAt: now.subtract(const Duration(minutes: 30)),
        closeAt: now.add(const Duration(minutes: 30)),
        durationMinutes: 45,
        questions: const [
          ExamQuestion(
            number: 1,
            question: 'Đạo hàm của x^2 là gì?',
            options: [
              ExamOption(label: 'A', text: '2x', isCorrect: true),
              ExamOption(label: 'B', text: 'x', isCorrect: false),
            ],
          ),
          ExamQuestion(
            number: 2,
            question: 'Nguyên hàm của 2x là gì?',
            options: [
              ExamOption(label: 'A', text: '2', isCorrect: false),
              ExamOption(label: 'B', text: 'x^2 + C', isCorrect: true),
            ],
          ),
        ],
      );

      final completedAssignment = AssignmentModel(
        id: 'a-done',
        assignmentCode: 1,
        classId: _classId,
        title: 'Đề ôn Giải tích 1',
        description: examConfig.encodeDescription(),
        questionsJson: examConfig.questions.map((q) => q.toMap()).toList(),
        maxScore: 10,
        createdAt: now.subtract(const Duration(days: 2)),
      );
      final pendingVivaAssignment = AssignmentModel(
        id: 'a-pending-viva',
        assignmentCode: 2,
        classId: _classId,
        title: 'Giới hạn hàm số',
        description: examConfig.encodeDescription(),
        questionsJson: examConfig.questions.map((q) => q.toMap()).toList(),
        maxScore: 10,
        createdAt: now.subtract(const Duration(days: 1)),
      );

      final fakeAssignments = _FakeAssignmentsService([
        pendingVivaAssignment,
        completedAssignment,
      ]);
      final fakeSubmissions = _FakeSubmissionsService();
      // Bài 1 đã hoàn thành vấn đáp, đúng câu 1 (A), sai câu 2 (chọn A thay vì B)
      final sub1 = await fakeSubmissions.create(
        assignmentId: completedAssignment.id,
        studentId: _studentId,
        quizAnswers: const StudentQuizSubmissionData(
          answers: {'1': 'A', '2': 'A'},
        ).toQuizAnswersList(),
        autoScore: 5.0,
      );
      await fakeSubmissions.update(sub1.id, interviewCompleted: true);
      // Bài 2 chưa hoàn thành vấn đáp
      await fakeSubmissions.create(
        assignmentId: pendingVivaAssignment.id,
        studentId: _studentId,
        quizAnswers: const StudentQuizSubmissionData(
          answers: {'1': 'B', '2': 'A'},
        ).toQuizAnswersList(),
        autoScore: 0.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentWrongQuestionsView(
              studentProfile: student,
              enrollments: [enrollment],
              isLoadingClasses: false,
              onRefreshClasses: () async {},
              assignmentsService: fakeAssignments,
              submissionsService: fakeSubmissions,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Cấp 1: Danh sách lớp học
      expect(find.text('Câu sai theo lớp học'), findsOneWidget);
      expect(find.text('Giải tích 1'), findsOneWidget);
      expect(find.textContaining('1 câu sai (1 bài)'), findsOneWidget);

      await tester.tap(find.text('Giải tích 1'));
      await tester.pumpAndSettle();

      // Cấp 2: Danh sách bài tập trong lớp
      expect(find.byType(StudentClassWrongAssignmentsScreen), findsOneWidget);
      expect(find.text('Đề ôn Giải tích 1'), findsOneWidget);
      expect(find.text('Giới hạn hàm số'), findsOneWidget);
      expect(find.textContaining('Sai 1/2 câu'), findsOneWidget);
      expect(find.textContaining('Chưa làm xong vấn đáp'), findsOneWidget);

      await tester.tap(find.text('Đề ôn Giải tích 1'));
      await tester.pumpAndSettle();

      // Cấp 3: Render chỉ các câu làm sai (Câu 2), ẩn câu đúng (Câu 1)
      expect(
        find.byType(StudentAssignmentWrongQuestionsScreen),
        findsOneWidget,
      );
      expect(find.textContaining('Nguyên hàm của 2x là gì?'), findsOneWidget);
      expect(find.textContaining('Đạo hàm của x^2 là gì?'), findsNothing);
      expect(find.text('Bạn chọn'), findsOneWidget);
      expect(find.text('Đáp án đúng'), findsOneWidget);
    },
  );

  testWidgets(
    'student home removes exam bank and quick survey, shows completion percentage progress',
    (tester) async {
      const student = UserProfile(
        id: _studentId,
        email: 'tester@gmail.com',
        fullName: 'Nguyen Van A',
        role: 'student',
        studentCode: 100001,
      );
      final classModel = ClassModel(
        id: _classId,
        classCode: 1,
        courseId: _courseId,
        lecturerId: _lecturerId,
        name: 'IT1',
        semester: '20261',
        room: 'D3-301',
        status: 'active',
        course: const CourseModel(
          id: _courseId,
          courseCode: 1,
          name: 'Giải tích 1',
          credits: 4,
        ),
      );
      final enrollment = ClassStudentModel(
        id: 'enr-1',
        classId: _classId,
        studentId: _studentId,
        status: 'active',
        classInfo: classModel,
      );

      final fakeAssignments = _FakeAssignmentsService([
        const AssignmentModel(
          id: 'a-1',
          assignmentCode: 1,
          classId: _classId,
          title: 'Bài 1',
          maxScore: 10,
        ),
        const AssignmentModel(
          id: 'a-2',
          assignmentCode: 2,
          classId: _classId,
          title: 'Bài 2',
          maxScore: 10,
        ),
        const AssignmentModel(
          id: 'a-3',
          assignmentCode: 3,
          classId: _classId,
          title: 'Bài 3',
          maxScore: 10,
        ),
      ]);
      final fakeSubmissions = _FakeSubmissionsService();
      // Bài 1 đã hoàn thành cả vấn đáp -> tính hoàn thành (1/3 = 33%)
      final homeSub1 = await fakeSubmissions.create(
        assignmentId: 'a-1',
        studentId: _studentId,
        quizAnswers: const StudentQuizSubmissionData(
          answers: {'1': 'A'},
        ).toQuizAnswersList(),
      );
      await fakeSubmissions.update(homeSub1.id, interviewCompleted: true);
      // Bài 2 chưa xong vấn đáp -> chưa tính hoàn thành
      await fakeSubmissions.create(
        assignmentId: 'a-2',
        studentId: _studentId,
        quizAnswers: const StudentQuizSubmissionData(
          answers: {'1': 'B'},
        ).toQuizAnswersList(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StudentHomeScreen(
            profile: student,
            onSignOut: () async {},
            onProfileUpdated: () async {},
            classStudentsService: _FakeClassStudentsService([enrollment]),
            assignmentsService: fakeAssignments,
            submissionsService: fakeSubmissions,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Đã xóa Kho đề, Khảo sát nhanh, Luyện F02
      expect(find.text('Kho đề'), findsNothing);
      expect(find.text('Khảo sát nhanh (Lần đầu)'), findsNothing);
      expect(find.text('Luyện F02'), findsNothing);

      // Thanh điều hướng còn 4 mục
      expect(find.text('Tổng quan'), findsOneWidget);
      expect(find.text('Lớp học'), findsOneWidget);
      expect(find.text('Câu sai'), findsOneWidget);
      expect(find.text('Cài đặt'), findsOneWidget);

      // Tiến độ học tập hiển thị đúng % bài làm đã hoàn thành (1/3 = 33%)
      expect(find.text('Tiến độ học tập'), findsOneWidget);
      expect(find.text('33%'), findsOneWidget);
      expect(find.text('1/3 bài hoàn thành'), findsOneWidget);
      expect(find.text('33% (1/3 bài)'), findsOneWidget);
      expect(find.text('33% (1/3)'), findsOneWidget);

      // Chuyển sang tab Câu sai
      await tester.tap(find.text('Câu sai'));
      await tester.pumpAndSettle();
      expect(find.text('Câu sai theo lớp học'), findsOneWidget);
    },
  );

  testWidgets(
    'student can review viva, see AI evaluation placeholder, and review wrong viva questions',
    (tester) async {
      const student = UserProfile(
        id: _studentId,
        email: 'tester@gmail.com',
        fullName: 'Nguyen Van A',
        role: 'student',
        studentCode: 100001,
      );
      final classModel = ClassModel(
        id: _classId,
        classCode: 1,
        courseId: _courseId,
        lecturerId: _lecturerId,
        name: 'IT1',
        semester: '20261',
        status: 'active',
        course: const CourseModel(
          id: _courseId,
          courseCode: 1,
          name: 'Giải tích 1',
          credits: 4,
        ),
      );
      final now = DateTime.now();
      final examConfig = AssignmentExamConfig(
        openAt: now.subtract(const Duration(minutes: 30)),
        closeAt: now.add(const Duration(minutes: 30)),
        durationMinutes: 45,
        questions: const [
          ExamQuestion(
            number: 1,
            question: 'Giới hạn của sin(x)/x khi x->0 là?',
            options: [
              ExamOption(label: 'A', text: '1', isCorrect: true),
              ExamOption(label: 'B', text: '0', isCorrect: false),
            ],
          ),
        ],
      );
      final assignment = AssignmentModel(
        id: 'a-viva-review',
        assignmentCode: 1,
        classId: _classId,
        title: 'Đề vấn đáp Giải tích',
        description: examConfig.encodeDescription(),
        questionsJson: examConfig.questions.map((q) => q.toMap()).toList(),
        maxScore: 10,
      );

      final fakeAssignments = _FakeAssignmentsService([assignment]);
      final fakeSubmissions = _FakeSubmissionsService();
      final createdVivaReview = await fakeSubmissions.create(
        assignmentId: assignment.id,
        studentId: _studentId,
        quizAnswers: const StudentQuizSubmissionData(
          answers: {'1': 'A'},
        ).toQuizAnswersList(),
        autoScore: 10.0,
      );
      await fakeSubmissions.update(
        createdVivaReview.id,
        interviewCompleted: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StudentClassDetailScreen(
            classModel: classModel,
            studentProfile: student,
            assignmentsService: fakeAssignments,
            submissionsService: fakeSubmissions,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Có cả nút Xem lại vấn đáp và Xem bài làm
      expect(find.text('Xem lại vấn đáp'), findsOneWidget);
      expect(find.text('Xem bài làm'), findsOneWidget);

      await tester.tap(find.text('Xem lại vấn đáp'));
      await tester.pumpAndSettle();

      expect(find.byType(StudentInterviewReviewScreen), findsOneWidget);
      expect(find.text('Đánh giá của AI'), findsOneWidget);
      expect(find.text('Đang phát triển'), findsAtLeastNWidgets(1));

      // Quay lại và mở Xem bài làm -> cũng có thẻ Đánh giá của AI (Đang phát triển)
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xem bài làm'));
      await tester.pumpAndSettle();

      expect(find.byType(StudentExamResultScreen), findsOneWidget);
      expect(find.text('Đánh giá của AI'), findsOneWidget);
      expect(find.text('Đang phát triển'), findsOneWidget);

      // Kiểm tra mục Câu sai hiển thị câu vấn đáp sai khi có dữ liệu interviewAnswers
      final vivaSub = SubmissionModel(
        id: 'sub-viva-wrong',
        assignmentId: assignment.id,
        studentId: _studentId,
        quizAnswers: const StudentQuizSubmissionData(
          answers: {'1': 'A'},
        ).toQuizAnswersList(),
        autoScore: 10.0,
        interviewCompleted: true,
        interviewAnswers: const [
          InterviewQuestionRecord(
            number: 1,
            question: 'Vì sao lim(sin x / x) = 1?',
            studentAnswer: 'Vì sin x ~ x khi x -> 0.',
            isCorrect: true,
          ),
          InterviewQuestionRecord(
            number: 2,
            question: 'Có dùng tương đương sin(3x) ~ 3x trong hiệu được không?',
            studentAnswer: 'Có thể thay trực tiếp.',
            expectedAnswer: 'Không được thay trong hiệu khi triệt tiêu bậc 1.',
            isCorrect: false,
          ),
        ],
      );
      final vivaQuizData = StudentQuizSubmissionData.resolveFromSubmission(
        vivaSub,
      )!;

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: StudentAssignmentWrongQuestionsScreen(
            classModel: classModel,
            assignment: assignment,
            examConfig: examConfig,
            submission: vivaSub,
            quizData: vivaQuizData,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Câu vấn đáp sai (1)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Câu vấn đáp sai (1)'), findsOneWidget);
      expect(
        find.textContaining('Có dùng tương đương sin(3x) ~ 3x'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Vì sao lim(sin x / x) = 1?'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'true/false exam questions grade per statement, save viva answer, and lecturer reviews viva',
    (tester) async {
      const student = UserProfile(
        id: _studentId,
        email: 'tester@gmail.com',
        fullName: 'Nguyen Van A',
        role: 'student',
        studentCode: 100001,
      );
      final now = DateTime.now();
      final tfConfig = AssignmentExamConfig(
        openAt: now.subtract(const Duration(minutes: 30)),
        closeAt: now.add(const Duration(minutes: 30)),
        durationMinutes: 45,
        questions: const [
          ExamQuestion(
            number: 1,
            question: 'Chọn đúng hoặc sai cho các mệnh đề sau:',
            type: ExamQuestionType.trueFalse,
            options: [
              ExamOption(label: 'A', text: '2 + 2 = 4', isCorrect: true),
              ExamOption(label: 'B', text: '2 + 3 = 6', isCorrect: false),
            ],
          ),
        ],
      );
      final assignment = AssignmentModel(
        id: 'a-tf-viva',
        assignmentCode: 1,
        classId: _classId,
        title: 'Kiểm tra Đúng Sai & Vấn đáp',
        description: tfConfig.encodeDescription(),
        questionsJson: tfConfig.questions.map((q) => q.toMap()).toList(),
        maxScore: 10,
      );
      final fakeSubmissions = _FakeSubmissionsService();
      final fakeVivaAnswers = _FakeInterviewAnswersService();

      await tester.pumpWidget(
        MaterialApp(
          home: StudentExamTakingScreen(
            assignment: assignment,
            examConfig: tfConfig,
            studentProfile: student,
            submissionsService: fakeSubmissions,
          ),
        ),
      );
      await tester.pump();

      // Chọn ý A = Đúng (đúng), ý B = Đúng (sai) -> chưa đúng hết các ý của câu Đúng/Sai nên 0.0/10 điểm
      await tester.tap(find.byKey(const ValueKey('tf_1_A_true')));
      await tester.tap(find.byKey(const ValueKey('tf_1_B_true')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('submitExamButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Nộp bài').last);
      await tester.pumpAndSettle();

      // Sau khi nộp sang màn hình Vấn đáp AI -> nhập bài làm vấn đáp và bấm Hoàn thành
      expect(find.byType(StudentExamInterviewScreen), findsOneWidget);
      final subAfterQuiz = await fakeSubmissions.getByAssignmentAndStudent(
        assignmentId: assignment.id,
        studentId: _studentId,
      );
      expect(
        resolveSubmissionScore(subAfterQuiz!, tfConfig, maxScore: 10),
        0.0,
      );

      await tester.enterText(
        find.byKey(const ValueKey('interviewAnswerField')),
        'Em chứng minh mệnh đề A đúng vì 2 + 2 = 4.',
      );
      // Mở VivaScreen trực tiếp với fakeVivaAnswers để xác nhận lưu viva_answers
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: StudentExamInterviewScreen(
            assignment: assignment,
            submission: subAfterQuiz,
            submissionsService: fakeSubmissions,
            interviewAnswersService: fakeVivaAnswers,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('interviewAnswerField')),
        'Em chứng minh mệnh đề A đúng vì 2 + 2 = 4.',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('completeInterviewButton')));
      await tester.tap(find.byKey(const ValueKey('completeInterviewButton')));
      await tester.pumpAndSettle();

      final savedViva = await fakeVivaAnswers.getBySubmission(subAfterQuiz.id);
      expect(savedViva, hasLength(1));
      expect(
        savedViva.single.studentAnswer,
        'Em chứng minh mệnh đề A đúng vì 2 + 2 = 4.',
      );

      // Giảng viên vào Bài nộp của học sinh -> bấm Xem vấn đáp -> thấy bài làm vấn đáp của học sinh
      final completedSub = (await fakeSubmissions.getById(subAfterQuiz.id))!;
      expect(completedSub.interviewCompleted, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: LecturerAssignmentDetailScreen(
            assignment: assignment,
            submissionsService: fakeSubmissions,
            interviewAnswersService: fakeVivaAnswers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Bài nộp của học sinh'));
      await tester.pumpAndSettle();

      expect(find.text('Xem vấn đáp'), findsOneWidget);
      await tester.tap(find.text('Xem vấn đáp'));
      await tester.pumpAndSettle();

      expect(find.byType(LecturerInterviewReviewScreen), findsOneWidget);
      expect(
        find.textContaining('Em chứng minh mệnh đề A đúng vì 2 + 2 = 4.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('LatexText renders inline/display LaTeX and falls back safely on invalid syntax', (
    tester,
  ) async {
    final segments = parseLatexSegments(
      r'Xét giới hạn $\lim\limits_{x \to 0^+} x^a (\ln x)^b$ với $(a, b)$',
    );
    expect(segments.where((s) => s.isMath).length, 2);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LatexText(
                r'Xét giới hạn $\lim\limits_{x \to 0^+} x^a (\ln x)^b$ với $(a, b)$ sau:',
                prefixSpan: TextSpan(
                  text: 'Câu 5. ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: TextStyle(fontWeight: FontWeight.w400),
              ),
              LatexText(r'Lỗi cú pháp $\dfrac{1$ vẫn hiển thị an toàn'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Math), findsNWidgets(3));
    expect(find.textContaining('Câu 5.'), findsOneWidget);
  });

  testWidgets('Settings tab keeps MethusFloatingNavBar visible for Student and Lecturer', (
    tester,
  ) async {
    const student = UserProfile(
      id: _studentId,
      email: 'sv@gmail.com',
      fullName: 'Nguyễn Anh Tuấn',
      role: 'student',
      studentCode: 100002,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: StudentHomeScreen(
          profile: student,
          onSignOut: () async {},
          onProfileUpdated: () async {},
          classStudentsService: _FakeClassStudentsService(const []),
          assignmentsService: _FakeAssignmentsService(const []),
          submissionsService: _FakeSubmissionsService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();

    expect(find.byType(AccountSettingsScreen), findsOneWidget);
    expect(find.byType(MethusFloatingNavBar), findsOneWidget);
    expect(find.text('Ảnh đại diện được đồng bộ từ tài khoản Google.'), findsOneWidget);

    const lecturer = UserProfile(
      id: _lecturerId,
      email: 'gv@gmail.com',
      fullName: 'Giảng viên A',
      role: 'lecturer',
    );

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: LecturerHomeScreen(
          profile: lecturer,
          onSignOut: () async {},
          onProfileUpdated: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();

    expect(find.byType(AccountSettingsScreen), findsOneWidget);
    expect(find.byType(MethusFloatingNavBar), findsOneWidget);
  });

  testWidgets(
    'exam config supports auto-numbering, append file, shuffle, question count with auto TF split, and even all-or-nothing TF scoring',
    (tester) async {
      // 1) Kiểm tra tự động đánh số câu 1..N kể cả khi file ghi trùng "Câu 1." hoặc "Câu ..."
      final docxBytes = File('lib/assets/cauhoi_mau.docx').readAsBytesSync();
      final parsed = parseQuestionsFromDocx(docxBytes);
      expect(parsed, isNotEmpty);
      for (var i = 0; i < parsed.length; i++) {
        expect(parsed[i].number, i + 1);
      }

      // 2) Kiểm tra tự phân bổ câu Đúng/Sai + đảo câu + chia điểm đều (Đúng/Sai đúng hết mới có điểm)
      final bank = <ExamQuestion>[
        for (var i = 1; i <= 6; i++)
          ExamQuestion(
            number: i,
            question: 'Câu trắc nghiệm $i',
            options: const [
              ExamOption(label: 'A', text: 'Sai', isCorrect: false),
              ExamOption(label: 'B', text: 'Đúng', isCorrect: true),
            ],
          ),
        for (var i = 7; i <= 10; i++)
          ExamQuestion(
            number: i,
            question: 'Câu đúng sai $i',
            type: ExamQuestionType.trueFalse,
            options: const [
              ExamOption(label: 'A', text: 'Ý 1', isCorrect: true),
              ExamOption(label: 'B', text: 'Ý 2', isCorrect: false),
            ],
          ),
      ];
      // Ngân hàng 10 câu (6 TN + 4 Đ/S) -> nhập 5 câu => tự chia 3 TN + 2 Đ/S
      final config = AssignmentExamConfig(
        questions: bank,
        shuffleQuestions: true,
        questionsPerExam: 5,
      );
      expect(config.effectiveDistribution, (
        total: 5,
        singleChoice: 3,
        trueFalse: 2,
      ));

      final generated = config.generateAttemptQuestions();
      expect(generated, hasLength(5));
      expect(generated.where((q) => q.isTrueFalse).length, 2);
      expect(generated.where((q) => !q.isTrueFalse).length, 3);

      // Chấm điểm chia đều (5 câu, thang 10 => 2.0 điểm/câu):
      // đúng 1 TN + đúng hết 1 Đ/S + đúng 1/2 ý ở câu Đ/S thứ 2 => 2/5 câu = 4.0 điểm
      final scQ = generated.firstWhere((q) => !q.isTrueFalse);
      final tfQs = generated.where((q) => q.isTrueFalse).toList();
      final subData = StudentQuizSubmissionData(
        answers: {'${scQ.number}': 'B'},
        trueFalseAnswers: {
          '${tfQs[0].number}': {'A': true, 'B': false}, // đúng hết => +2.0
          '${tfQs[1].number}': {'A': true, 'B': true}, // sai 1 ý => 0.0
        },
        selectedQuestionNumbers: generated.map((q) => q.number).toList(),
      );
      final eval = subData.evaluate(generated, maxScore: 10);
      expect(eval.correctCount, 2);
      expect(eval.autoScore, 4.0);

      // 3) Kiểm tra giao diện Giảng viên: thêm câu hỏi từ file, nhập số câu tự chia Đúng/Sai, bật đảo câu và lưu cấu hình
      var pickCount = 0;
      final assignment = AssignmentModel(
        id: _assignmentId,
        assignmentCode: 1,
        classId: _classId,
        title: 'Đề cấu hình tự động',
        description: AssignmentExamConfig(questions: bank).encodeDescription(),
        maxScore: 10,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LecturerAssignmentDetailScreen(
            assignment: assignment,
            onPickDocxFile: () async {
              pickCount++;
              return (name: 'them_$pickCount.docx', bytes: docxBytes);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Mở mục "Cấu hình đề thi" (>) (mặc định đang thu gọn) rồi bấm "Thêm câu hỏi từ file Word"
      await tester.tap(find.byKey(const ValueKey('sectionExamConfigToggle')));
      await tester.pumpAndSettle();

      final appendBtn = find.byKey(const ValueKey('appendDocxButton'));
      await tester.ensureVisible(appendBtn);
      await tester.pumpAndSettle();
      await tester.tap(appendBtn);
      await tester.pumpAndSettle();

      final expectedTotalAfterAppend = bank.length + parsed.length;
      expect(find.text('$expectedTotalAfterAppend câu hỏi'), findsOneWidget);

      // Nhập Số câu hỏi trắc nghiệm = 4 và Số câu Đúng / Sai = 2
      final scField = find.byKey(const ValueKey('singleChoiceCountField'));
      await tester.ensureVisible(scField);
      await tester.pumpAndSettle();
      await tester.enterText(scField, '4');
      await tester.pumpAndSettle();

      final tfField = find.byKey(const ValueKey('trueFalseCountField'));
      await tester.ensureVisible(tfField);
      await tester.pumpAndSettle();
      await tester.enterText(tfField, '2');
      await tester.pumpAndSettle();

      expect(
        find.text('Cơ cấu 1 đề: 6 câu (4 Trắc nghiệm • 2 Đúng / Sai)'),
        findsOneWidget,
      );

      // Bật Đảo câu hỏi và bấm Lưu cấu hình đề thi
      final shuffleSwitch = find.byKey(const ValueKey('shuffleQuestionsSwitch'));
      await tester.ensureVisible(shuffleSwitch);
      await tester.pumpAndSettle();
      await tester.tap(shuffleSwitch);
      await tester.pumpAndSettle();

      final saveCfgBtn = find.byKey(const ValueKey('saveExamConfigButton'));
      await tester.ensureVisible(saveCfgBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveCfgBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Đã lưu thời gian mở kíp thi & thời gian làm bài.'),
        findsOneWidget,
      );
      ScaffoldMessenger.of(
        tester.element(find.byType(LecturerAssignmentDetailScreen)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      // Mở mục "Danh sách câu hỏi" (>) để xem danh sách câu hỏi ngay bên dưới
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      final listToggle = find.byKey(const ValueKey('sectionQuestionListToggle'));
      await tester.tap(listToggle);
      await tester.pumpAndSettle();

      expect(find.text('$expectedTotalAfterAppend câu'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Câu 1.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Câu 1.'), findsWidgets);
    },
  );

  test(
    'quiz_answers serializes as ordered JSONB array merging single-choice, true/false, and null unanswered',
    () {
      const data = StudentQuizSubmissionData(
        selectedQuestionNumbers: [32, 26, 9, 23, 5],
        answers: {'5': 'A', '9': 'B', '32': 'C'},
        trueFalseAnswers: {
          '23': {'B': false, 'A': true, 'C': true},
        },
      );

      final encoded = data.toQuizAnswersList();
      expect(encoded, [
        {'question': 32, 'answer': 'C'},
        {'question': 26, 'answer': null},
        {'question': 9, 'answer': 'B'},
        {
          'question': 23,
          'answer': {'A': true, 'B': false, 'C': true},
        },
        {'question': 5, 'answer': 'A'},
      ]);

      final sub = SubmissionModel(
        id: 'sub-ordered',
        assignmentId: 'a-1',
        studentId: _studentId,
        quizAnswers: encoded,
        autoScore: 6.0,
        submitReason: StudentQuizSubmissionData.reasonManual,
      );
      final resolved = StudentQuizSubmissionData.resolveFromSubmission(sub)!;
      expect(resolved.selectedQuestionNumbers, [32, 26, 9, 23, 5]);
      expect(resolved.answers, {'32': 'C', '9': 'B', '5': 'A'});
      expect(resolved.trueFalseAnswers, {
        '23': {'A': true, 'B': false, 'C': true},
      });
    },
  );
}

class _FakeClassStudentsService extends ClassStudentsService {
  _FakeClassStudentsService(this._items);

  final List<ClassStudentModel> _items;

  @override
  Future<List<ClassStudentModel>> getClassesForStudent(
    String studentId, {
    String? status = 'active',
  }) async => _items;
}

class _FakeAssignmentsService extends AssignmentsService {
  _FakeAssignmentsService(this._items);

  final List<AssignmentModel> _items;

  @override
  Future<List<AssignmentModel>> getByClass(String classId) async =>
      _items.where((a) => a.classId == classId).toList();

  @override
  Future<List<AssignmentModel>> getByClasses(List<String> classIds) async =>
      _items.where((a) => classIds.contains(a.classId)).toList();
}

class _FakeSubmissionsService extends SubmissionsService {
  final Map<String, SubmissionModel> _byKey = {};

  String _key(String assignmentId, String studentId) =>
      '$assignmentId::$studentId';

  @override
  Future<SubmissionModel?> getById(String id) async {
    for (final s in _byKey.values) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Future<List<SubmissionModel>> getByAssignment(String assignmentId) async =>
      _byKey.values.where((s) => s.assignmentId == assignmentId).toList();

  @override
  Future<List<SubmissionModel>> getByStudent(String studentId) async =>
      _byKey.values.where((s) => s.studentId == studentId).toList();

  @override
  Future<SubmissionModel?> getByAssignmentAndStudent({
    required String assignmentId,
    required String studentId,
  }) async => _byKey[_key(assignmentId, studentId)];

  @override
  Future<SubmissionModel> create({
    required String assignmentId,
    required String studentId,
    String? fileUrl,
    String? content,
    Object? quizAnswers,
    double? autoScore,
    String? submitReason,
  }) async {
    final k = _key(assignmentId, studentId);
    if (_byKey.containsKey(k)) {
      throw Exception('DUPLICATE_SUBMISSION');
    }
    final model = SubmissionModel(
      id: 'sub-${_byKey.length + 1}',
      assignmentId: assignmentId,
      studentId: studentId,
      fileUrl: fileUrl,
      content: content,
      quizAnswers: quizAnswers,
      autoScore: autoScore,
      submitReason: submitReason,
      submittedAt: DateTime.now(),
    );
    _byKey[k] = model;
    return model;
  }

  @override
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
    final entry = _byKey.entries.firstWhere((e) => e.value.id == id);
    final old = entry.value;
    final updated = SubmissionModel(
      id: old.id,
      assignmentId: old.assignmentId,
      studentId: old.studentId,
      fileUrl: fileUrl ?? old.fileUrl,
      content: content ?? old.content,
      quizAnswers: quizAnswers ?? old.quizAnswers,
      autoScore: autoScore ?? old.autoScore,
      submitReason: submitReason ?? old.submitReason,
      score: score ?? old.score,
      feedback: feedback ?? old.feedback,
      interviewCompleted: interviewCompleted ?? old.interviewCompleted,
      interviewCompletedAt: interviewCompletedAt ?? old.interviewCompletedAt,
      interviewScore: interviewScore ?? old.interviewScore,
      interviewAiFeedback: interviewAiFeedback ?? old.interviewAiFeedback,
      interviewAnswers: old.interviewAnswers,
      submittedAt: old.submittedAt,
      student: old.student,
    );
    _byKey[entry.key] = updated;
    return updated;
  }
}

class _FakeInterviewAnswersService extends InterviewAnswersService {
  final Map<String, List<InterviewQuestionRecord>> _bySub = {};

  @override
  Future<List<InterviewQuestionRecord>> getBySubmission(String submissionId) async =>
      _bySub[submissionId] ?? const [];

  @override
  Future<List<InterviewQuestionRecord>> upsertAnswers({
    required String submissionId,
    required List<InterviewQuestionRecord> records,
  }) async {
    _bySub[submissionId] = List<InterviewQuestionRecord>.from(records);
    return _bySub[submissionId]!;
  }

  @override
  Future<InterviewQuestionRecord?> reviewAnswer({
    required String submissionId,
    required int questionNumber,
    required String questionText,
    bool? isCorrect,
    String? expectedAnswer,
    String? lecturerFeedback,
  }) async {
    final current = List<InterviewQuestionRecord>.from(
      _bySub[submissionId] ?? const [],
    );
    final idx = current.indexWhere((r) => r.number == questionNumber);
    final updated = InterviewQuestionRecord(
      submissionId: submissionId,
      number: questionNumber,
      question: questionText,
      studentAnswer: idx >= 0 ? current[idx].studentAnswer : null,
      expectedAnswer: expectedAnswer,
      isCorrect: isCorrect,
      lecturerFeedback: lecturerFeedback,
    );
    if (idx >= 0) {
      current[idx] = updated;
    } else {
      current.add(updated);
    }
    _bySub[submissionId] = current;
    return updated;
  }
}
