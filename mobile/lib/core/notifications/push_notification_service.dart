import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';
import 'device_identity_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint('Firebase background init skipped: $error');
  }
}

class PushClientStatus {
  const PushClientStatus({
    this.initialized = false,
    this.localNotificationsReady = false,
    this.firebaseReady = false,
    this.permissionGranted = false,
    this.backendRegistered = false,
    this.deviceId,
    this.fcmTarget,
    this.registeredStudentCode,
    this.lastError,
  });

  final bool initialized;
  final bool localNotificationsReady;
  final bool firebaseReady;
  final bool permissionGranted;
  final bool backendRegistered;
  final String? deviceId;
  final String? fcmTarget;
  final String? registeredStudentCode;
  final String? lastError;

  PushClientStatus copyWith({
    bool? initialized,
    bool? localNotificationsReady,
    bool? firebaseReady,
    bool? permissionGranted,
    bool? backendRegistered,
    String? deviceId,
    String? fcmTarget,
    String? registeredStudentCode,
    String? lastError,
    bool clearLastError = false,
    bool clearStudentCode = false,
  }) {
    return PushClientStatus(
      initialized: initialized ?? this.initialized,
      localNotificationsReady:
          localNotificationsReady ?? this.localNotificationsReady,
      firebaseReady: firebaseReady ?? this.firebaseReady,
      permissionGranted: permissionGranted ?? this.permissionGranted,
      backendRegistered: backendRegistered ?? this.backendRegistered,
      deviceId: deviceId ?? this.deviceId,
      fcmTarget: fcmTarget ?? this.fcmTarget,
      registeredStudentCode: clearStudentCode
          ? null
          : (registeredStudentCode ?? this.registeredStudentCode),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((
  ref,
) {
  final service = PushNotificationService(
    ref.watch(dioProvider),
    ref.watch(deviceIdentityServiceProvider),
    messagingFactory: () => FirebaseMessaging.instance,
    localNotifications: FlutterLocalNotificationsPlugin(),
  );
  ref.onDispose(service.dispose);
  return service;
});

class PushNotificationService {
  PushNotificationService(
    this._dio,
    this._deviceIdentityService, {
    this._messagingFactory,
    this._localNotifications,
    this._firebaseInitializer,
  });

  static const channelId = 'student_notifications';
  static const channelName = 'Thông báo sinh viên';
  static const channelDescription =
      'Thông báo học vụ và nhắc nhở dành cho sinh viên DUT';

  final Dio _dio;
  final DeviceIdentityService _deviceIdentityService;
  final FirebaseMessaging Function()? _messagingFactory;
  final FlutterLocalNotificationsPlugin? _localNotifications;
  final Future<void> Function()? _firebaseInitializer;

  final _subscriptions = <StreamSubscription<dynamic>>[];
  final statusNotifier = ValueNotifier<PushClientStatus>(
    const PushClientStatus(),
  );

  void Function(String notificationId)? _onOpenNotification;
  FirebaseMessaging? _messaging;
  String? _activeStudentCode;
  String? _pendingNotificationId;
  bool _isInitializing = false;

  PushClientStatus get status => statusNotifier.value;

  bool get _isAndroidMobile =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  String? consumePendingNotificationId() {
    final pending = _pendingNotificationId;
    _pendingNotificationId = null;
    return pending;
  }

  Future<void> initialize({
    void Function(String notificationId)? onOpenNotification,
  }) async {
    if (onOpenNotification != null) {
      _onOpenNotification = onOpenNotification;
    }

    if (status.initialized || _isInitializing) {
      return;
    }

    _isInitializing = true;
    try {
      final deviceId = await _deviceIdentityService.getOrCreateDeviceId();
      var localReady = false;
      var permissionGranted = false;
      var firebaseReady = false;

      if (_isAndroidMobile && _localNotifications != null) {
        try {
          await _initializeLocalNotifications();
          localReady = true;
          final androidPlugin = _localNotifications
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();
          if (androidPlugin != null) {
            final granted =
                await androidPlugin.requestNotificationsPermission();
            permissionGranted = granted ?? true;
          }
        } catch (error) {
          debugPrint('Không thể khởi tạo local notification Android: $error');
        }
      }

      if (!kIsWeb && _messagingFactory != null) {
        try {
          if (_firebaseInitializer != null) {
            await _firebaseInitializer();
          } else {
            await Firebase.initializeApp();
          }
          _messaging = _messagingFactory();
          firebaseReady = true;
          FirebaseMessaging.onBackgroundMessage(
            firebaseMessagingBackgroundHandler,
          );

          final settings = await _messaging!.requestPermission(
            alert: true,
            badge: true,
            sound: true,
          );
          if (settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional) {
            permissionGranted = true;
          }

          _subscriptions.add(_messaging!.onRegistered.listen(_handleRegistered));
          _subscriptions.add(
            _messaging!.onUnregistered.listen(_handleUnregistered),
          );
          _subscriptions.add(
            FirebaseMessaging.onMessage.listen(_showForegroundNotification),
          );
          _subscriptions.add(
            FirebaseMessaging.onMessageOpenedApp.listen(_openRemoteMessage),
          );

          await _messaging!.register();

          final initialMessage = await _messaging!.getInitialMessage();
          if (initialMessage != null) {
            _openRemoteMessage(initialMessage);
          }
        } catch (error) {
          debugPrint('Firebase Messaging chưa khả dụng (chế độ cục bộ): $error');
        }
      }

      statusNotifier.value = status.copyWith(
        initialized: true,
        localNotificationsReady: localReady,
        firebaseReady: firebaseReady,
        permissionGranted: permissionGranted,
        deviceId: deviceId,
        clearLastError: true,
      );

      if (_activeStudentCode == null && AppConfig.developmentStudentId.isNotEmpty) {
        _activeStudentCode = AppConfig.developmentStudentId;
      }
      if (_activeStudentCode != null &&
          _activeStudentCode!.isNotEmpty &&
          status.fcmTarget != null &&
          status.fcmTarget!.isNotEmpty) {
        await _registerTarget(_activeStudentCode!, status.fcmTarget!);
      }
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> syncForStudent(String studentCode) async {
    final cleanCode = studentCode.trim();
    if (cleanCode.isEmpty) return;

    _activeStudentCode = cleanCode;
    await initialize();

    if (_isAndroidMobile && !status.permissionGranted && _localNotifications != null) {
      try {
        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted = await androidPlugin?.requestNotificationsPermission();
        if (granted != null) {
          statusNotifier.value = status.copyWith(permissionGranted: granted);
        }
      } catch (_) {}
    }

    if (status.firebaseReady && _messaging != null) {
      try {
        if (status.fcmTarget == null || status.fcmTarget!.isEmpty) {
          await _messaging!.register();
        }
      } catch (_) {}
    }

    final target = status.fcmTarget;
    if (target != null && target.isNotEmpty) {
      await _registerTarget(cleanCode, target);
    }
  }

  Future<void> unregisterForStudent(String studentCode) async {
    final cleanCode = studentCode.trim();
    if (cleanCode.isEmpty) return;

    _activeStudentCode = null;
    try {
      final deviceId =
          status.deviceId ?? await _deviceIdentityService.getOrCreateDeviceId();
      await _dio.delete<void>(
        '/api/devices/$deviceId',
        queryParameters: {'student_id': cleanCode},
      );
      statusNotifier.value = status.copyWith(
        backendRegistered: false,
        clearStudentCode: true,
      );
    } catch (error) {
      debugPrint('Không thể hủy đăng ký thiết bị với backend: $error');
    }
  }

  Future<void> _initializeLocalNotifications() async {
    final local = _localNotifications;
    if (local == null) return;

    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await local.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        final notificationId = response.payload;
        if (notificationId != null && notificationId.isNotEmpty) {
          _dispatchOpenNotification(notificationId);
        }
      },
    );

    const channel = AndroidNotificationChannel(
      channelId,
      channelName,
      description: channelDescription,
      importance: Importance.max,
    );
    await local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
  }

  Future<void> _registerTarget(String studentId, String fid) async {
    if (studentId.isEmpty || fid.isEmpty) {
      return;
    }
    try {
      final deviceId =
          status.deviceId ?? await _deviceIdentityService.getOrCreateDeviceId();
      await _dio.post<void>(
        '/api/devices/register',
        data: {
          'student_id': studentId,
          'fid': fid,
          'platform': _platformName,
          'device_id': deviceId,
          'app_version': '0.1.0',
        },
      );
      statusNotifier.value = status.copyWith(
        deviceId: deviceId,
        fcmTarget: fid,
        registeredStudentCode: studentId,
        backendRegistered: true,
        clearLastError: true,
      );
    } catch (error) {
      statusNotifier.value = status.copyWith(
        backendRegistered: false,
        lastError: error.toString(),
      );
      rethrow;
    }
  }

  void _handleRegistered(String fid) {
    statusNotifier.value = status.copyWith(fcmTarget: fid);
    final studentId = _activeStudentCode?.isNotEmpty == true
        ? _activeStudentCode!
        : AppConfig.developmentStudentId;
    if (studentId.isEmpty) return;

    unawaited(
      _registerTarget(studentId, fid).catchError((
        Object error,
        StackTrace stack,
      ) {
        debugPrint('Không thể đăng ký FID với backend: $error\n$stack');
      }),
    );
  }

  void _handleUnregistered(String fid) {
    final studentId = _activeStudentCode?.isNotEmpty == true
        ? _activeStudentCode!
        : AppConfig.developmentStudentId;
    if (studentId.isEmpty) return;

    unawaited(
      unregisterForStudent(studentId).catchError((
        Object error,
        StackTrace stack,
      ) {
        debugPrint(
          'Không thể hủy đăng ký thiết bị với backend: $error\n$stack',
        );
      }),
    );
  }

  Future<void> showLocalNotification({
    required String title,
    required String body,
    String? notificationId,
  }) async {
    if (!_isAndroidMobile || _localNotifications == null) {
      return;
    }
    if (!status.localNotificationsReady) {
      await _initializeLocalNotifications();
      statusNotifier.value = status.copyWith(localNotificationsReady: true);
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
      ),
    );

    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
      title: title,
      body: body,
      notificationDetails: details,
      payload: notificationId,
    );
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final title = message.notification?.title ?? 'Thông báo mới';
    final body = message.notification?.body ?? '';
    final notificationId = message.data['notification_id']?.toString();

    await showLocalNotification(
      title: title,
      body: body,
      notificationId: notificationId,
    );
  }

  void _openRemoteMessage(RemoteMessage message) {
    final notificationId = message.data['notification_id']?.toString();
    if (notificationId != null && notificationId.isNotEmpty) {
      _dispatchOpenNotification(notificationId);
    }
  }

  void _dispatchOpenNotification(String notificationId) {
    if (_onOpenNotification != null) {
      _onOpenNotification!.call(notificationId);
    } else {
      _pendingNotificationId = notificationId;
    }
  }

  String get _platformName {
    if (kIsWeb) return 'WEB';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'IOS';
    if (defaultTargetPlatform == TargetPlatform.android) return 'ANDROID';
    throw UnsupportedError('Nền tảng chưa được hỗ trợ đăng ký push');
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    statusNotifier.dispose();
  }
}
