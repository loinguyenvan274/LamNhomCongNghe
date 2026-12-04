import 'package:dio/dio.dart';
import 'package:dut_student_notifications/core/network/api_client.dart';
import 'package:dut_student_notifications/core/notifications/device_identity_service.dart';
import 'package:dut_student_notifications/core/notifications/push_notification_service.dart';
import 'package:dut_student_notifications/features/auth/domain/user_session.dart';
import 'package:dut_student_notifications/features/auth/presentation/auth_controller.dart';
import 'package:dut_student_notifications/features/profile/presentation/widgets/push_notifications_settings_card.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

class MockDeviceIdentityService extends Mock implements DeviceIdentityService {}

class MockFirebaseMessaging extends Mock implements FirebaseMessaging {}

class _MockAuthController extends Notifier<AuthState>
    implements AuthController {
  _MockAuthController(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;

  @override
  Future<void> checkSavedSession() async {}

  @override
  Future<bool> login(String studentCode, String password) async => true;

  @override
  Future<void> logout() async {
    state = const AuthState();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PushNotificationService', () {
    late MockDio mockDio;
    late MockDeviceIdentityService mockIdentity;

    setUp(() {
      mockDio = MockDio();
      mockIdentity = MockDeviceIdentityService();
      when(
        () => mockIdentity.getOrCreateDeviceId(),
      ).thenAnswer((_) async => 'device-uuid-test-01');
      when(
        () => mockDio.post<void>(
          any(),
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => Response<void>(
          requestOptions: RequestOptions(path: '/api/devices/register'),
          statusCode: 201,
        ),
      );
      when(
        () => mockDio.delete<void>(
          any(),
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response<void>(
          requestOptions: RequestOptions(path: '/api/devices/device-uuid-test-01'),
          statusCode: 204,
        ),
      );
    });

    test(
      'initializes cleanly without crashing when Firebase is unconfigured',
      () async {
        final service = PushNotificationService(
          mockDio,
          mockIdentity,
          firebaseInitializer: () async =>
              throw StateError('No google-services.json configured'),
          messagingFactory: () => MockFirebaseMessaging(),
        );

        await service.initialize();

        expect(service.status.initialized, isTrue);
        expect(service.status.firebaseReady, isFalse);
        expect(service.status.deviceId, 'device-uuid-test-01');
        service.dispose();
      },
    );

    test(
      'syncForStudent registers stored target and unregisterForStudent deletes device',
      () async {
        final service = PushNotificationService(
          mockDio,
          mockIdentity,
        );

        await service.initialize();
        service.statusNotifier.value = service.status.copyWith(
          fcmTarget: 'fid-token-abc-123',
        );

        await service.syncForStudent('102230026');

        verify(
          () => mockDio.post<void>(
            '/api/devices/register',
            data: {
              'student_id': '102230026',
              'fid': 'fid-token-abc-123',
              'platform': 'ANDROID',
              'device_id': 'device-uuid-test-01',
              'app_version': '0.1.0',
            },
          ),
        ).called(1);
        expect(service.status.backendRegistered, isTrue);
        expect(service.status.registeredStudentCode, '102230026');

        await service.unregisterForStudent('102230026');

        verify(
          () => mockDio.delete<void>(
            '/api/devices/device-uuid-test-01',
            queryParameters: {'student_id': '102230026'},
          ),
        ).called(1);
        expect(service.status.backendRegistered, isFalse);
        expect(service.status.registeredStudentCode, isNull);
        service.dispose();
      },
    );

    testWidgets(
      'PushNotificationsSettingsCard displays live device and backend FCM status',
      (tester) async {
        final service = PushNotificationService(
          mockDio,
          mockIdentity,
        );
        service.statusNotifier.value = const PushClientStatus(
          initialized: true,
          localNotificationsReady: true,
          firebaseReady: true,
          permissionGranted: true,
          backendRegistered: true,
          deviceId: 'device-uuid-test-01',
          registeredStudentCode: '102230026',
        );

        const session = UserSession(
          studentCode: '102230026',
          fullName: 'Nguyễn Văn Lợi',
          className: '23T_Nhat1',
          faculty: 'CNTT',
          cohort: 'K2023',
          token: 'token-123',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dioProvider.overrideWithValue(mockDio),
              deviceIdentityServiceProvider.overrideWithValue(mockIdentity),
              pushNotificationServiceProvider.overrideWithValue(service),
              authControllerProvider.overrideWith(
                () => _MockAuthController(const AuthState(session: session)),
              ),
              devicePushStatusProvider.overrideWith(
                (ref) => Future.value({
                  'firebase_configured': true,
                  'registered_devices_count': 1,
                  'current_device_active': true,
                }),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: PushNotificationsSettingsCard()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Thông báo đẩy (Push Mobile)'), findsOneWidget);
        expect(find.text('FCM Sẵn sàng'), findsOneWidget);
        expect(find.text('Đã cấu hình Firebase Admin'), findsOneWidget);
        expect(find.text('Đã cấp quyền hiển thị'), findsOneWidget);
        expect(find.text('Kích hoạt & Đồng bộ'), findsOneWidget);
        expect(find.text('Thử thông báo'), findsOneWidget);
      },
    );
  });
}
