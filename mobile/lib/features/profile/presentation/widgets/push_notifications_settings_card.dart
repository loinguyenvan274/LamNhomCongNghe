import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/notifications/device_identity_service.dart';
import '../../../../core/notifications/push_notification_service.dart';
import '../../../../core/presentation/app_toast.dart';
import '../../../../core/presentation/warm_pearl_tokens.dart';
import '../../../auth/presentation/auth_controller.dart';

final devicePushStatusProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
      final studentCode =
          ref.watch(authControllerProvider).session?.studentCode ?? '';
      if (studentCode.isEmpty) return const {};

      final deviceId =
          await ref.read(deviceIdentityServiceProvider).getOrCreateDeviceId();
      try {
        final res = await ref.watch(dioProvider).get<dynamic>(
          '/api/devices/status',
          queryParameters: {
            'student_id': studentCode,
            'device_id': deviceId,
          },
        );
        final data = res.data is Map ? res.data['data'] : null;
        if (data is Map) {
          return Map<String, dynamic>.from(data);
        }
      } catch (_) {}
      return const {};
    });

class PushNotificationsSettingsCard extends ConsumerStatefulWidget {
  const PushNotificationsSettingsCard({super.key});

  @override
  ConsumerState<PushNotificationsSettingsCard> createState() =>
      _PushNotificationsSettingsCardState();
}

class _PushNotificationsSettingsCardState
    extends ConsumerState<PushNotificationsSettingsCard> {
  bool _isSyncing = false;
  bool _isTesting = false;

  Future<void> _handleSyncDevice() async {
    if (_isSyncing) return;
    final studentCode =
        ref.read(authControllerProvider).session?.studentCode ?? '';
    if (studentCode.isEmpty) return;

    setState(() => _isSyncing = true);
    try {
      final pushService = ref.read(pushNotificationServiceProvider);
      await pushService.syncForStudent(studentCode);
      ref.invalidate(devicePushStatusProvider);

      if (!mounted) return;
      final pushStatus = pushService.status;
      if (pushStatus.backendRegistered) {
        AppToast.showSuccess(
          context,
          'Đã đồng bộ thiết bị nhận thông báo đẩy FCM',
        );
      } else if (pushStatus.localNotificationsReady) {
        AppToast.showInfo(
          context,
          'Đã bật thông báo cục bộ Android (thiếu google-services.json để lấy FCM token)',
        );
      } else if (kIsWeb) {
        AppToast.showInfo(
          context,
          'Thông báo đẩy di động hoạt động trên ứng dụng Android',
        );
      } else {
        AppToast.showError(
          context,
          'Chưa cấp quyền thông báo hoặc chưa khởi tạo được kênh đẩy',
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Lỗi đồng bộ trạng thái thông báo đẩy');
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<void> _handleSendTestNotification() async {
    if (_isTesting) return;
    final studentCode =
        ref.read(authControllerProvider).session?.studentCode ?? '';
    if (studentCode.isEmpty) return;

    setState(() => _isTesting = true);
    try {
      final pushService = ref.read(pushNotificationServiceProvider);
      final pushStatus = pushService.status;
      final backendStatus =
          ref.read(devicePushStatusProvider).asData?.value ?? const {};
      final firebaseConfigured = backendStatus['firebase_configured'] == true;
      final currentDeviceActive =
          backendStatus['current_device_active'] == true;

      if (!kIsWeb &&
          firebaseConfigured &&
          currentDeviceActive &&
          pushStatus.deviceId != null) {
        await ref.read(dioProvider).post<void>(
          '/api/push/test',
          data: {
            'student_id': studentCode,
            'device_id': pushStatus.deviceId,
            'title': 'DUT Student Portal',
            'body': 'Kiểm tra kết nối thông báo đẩy FCM thành công!',
          },
        );
        if (mounted) {
          AppToast.showSuccess(context, 'Đã gửi yêu cầu thông báo đẩy FCM thử');
        }
      } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await pushService.showLocalNotification(
          title: 'DUT Student Portal',
          body: 'Thông báo Android cục bộ đã sẵn sàng trên thiết bị của bạn.',
        );
        if (mounted) {
          AppToast.showSuccess(
            context,
            'Đã hiển thị thông báo thử trên thanh trạng thái Android',
          );
        }
      } else {
        if (mounted) {
          AppToast.showInfo(
            context,
            'Cài đặt ứng dụng Android để thử nhận thông báo đẩy trực tiếp',
          );
        }
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Không thể gửi thông báo thử lúc này');
      }
    } finally {
      if (mounted) {
        setState(() => _isTesting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pushService = ref.watch(pushNotificationServiceProvider);
    final backendStatusAsync = ref.watch(devicePushStatusProvider);

    return ValueListenableBuilder<PushClientStatus>(
      valueListenable: pushService.statusNotifier,
      builder: (context, clientStatus, _) {
        final backendData = backendStatusAsync.asData?.value ?? const {};
        final firebaseConfigured = backendData['firebase_configured'] == true;
        final deviceCount =
            (backendData['registered_devices_count'] as num?)?.toInt() ?? 0;
        final currentDeviceActive =
            backendData['current_device_active'] == true ||
                clientStatus.backendRegistered;

        final String badgeText;
        final Color badgeBg;
        final Color badgeBorder;
        final Color badgeInk;

        if (currentDeviceActive && firebaseConfigured) {
          badgeText = 'FCM Sẵn sàng';
          badgeBg = WarmPearlColors.mintSoft;
          badgeBorder = WarmPearlColors.mintBorder;
          badgeInk = WarmPearlColors.mint;
        } else if (clientStatus.localNotificationsReady) {
          badgeText = 'Thông báo cục bộ';
          badgeBg = WarmPearlColors.appleBlueSoft;
          badgeBorder = WarmPearlColors.appleBlueBorder;
          badgeInk = WarmPearlColors.appleBlue;
        } else if (kIsWeb) {
          badgeText = 'Web Browser';
          badgeBg = WarmPearlColors.contentCardBg;
          badgeBorder = WarmPearlColors.outerHairline;
          badgeInk = WarmPearlColors.inkSecondary;
        } else {
          badgeText = 'Chưa kích hoạt';
          badgeBg = WarmPearlColors.amberTint;
          badgeBorder = WarmPearlColors.amber;
          badgeInk = const Color(0xFFB45309);
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: WarmPearlColors.glassBgStrong,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: WarmPearlColors.glassBorderStrong),
            boxShadow: WarmPearlShadows.glassSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: WarmPearlColors.appleBlueSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: WarmPearlColors.appleBlueBorder,
                      ),
                    ),
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: WarmPearlColors.appleBlue,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Thông báo đẩy (Push Mobile)',
                          style: TextStyle(
                            fontFamily: WarmPearlTypography.displayFont,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: WarmPearlColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Kênh Android & Firebase Cloud Messaging ($deviceCount thiết bị)',
                          style: const TextStyle(
                            fontFamily: WarmPearlTypography.bodyFont,
                            fontSize: 11.5,
                            color: WarmPearlColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: badgeBorder),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        fontFamily: WarmPearlTypography.displayFont,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: badgeInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: WarmPearlColors.contentCardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: WarmPearlColors.outerHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _statusLine(
                      'Server FCM',
                      firebaseConfigured
                          ? 'Đã cấu hình Firebase Admin'
                          : 'Chưa cấu hình khóa FCM trên server',
                    ),
                    const SizedBox(height: 6),
                    _statusLine(
                      'Quyền thông báo',
                      kIsWeb
                          ? 'Chỉ áp dụng cho app Android/iOS'
                          : (clientStatus.permissionGranted
                                ? 'Đã cấp quyền hiển thị'
                                : 'Chưa cấp quyền hoặc chưa bật'),
                    ),
                    if (clientStatus.deviceId != null) ...[
                      const SizedBox(height: 6),
                      _statusLine(
                        'Mã thiết bị',
                        clientStatus.deviceId!.length > 14
                            ? '${clientStatus.deviceId!.substring(0, 14)}...'
                            : clientStatus.deviceId!,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _isSyncing ? null : _handleSyncDevice,
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: WarmPearlColors.appleBlueSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: WarmPearlColors.appleBlueBorder,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: _isSyncing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: WarmPearlColors.appleBlue,
                                ),
                              )
                            : const Text(
                                'Kích hoạt & Đồng bộ',
                                style: TextStyle(
                                  fontFamily: WarmPearlTypography.displayFont,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: WarmPearlColors.appleBlue,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: _isTesting ? null : _handleSendTestNotification,
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: WarmPearlGradients.coralButton,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: const [
                            BoxShadow(
                              color: WarmPearlColors.coralGlow,
                              blurRadius: 12,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: _isTesting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Thử thông báo',
                                style: TextStyle(
                                  fontFamily: WarmPearlTypography.displayFont,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _statusLine(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: WarmPearlTypography.bodyFont,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: WarmPearlColors.inkMuted,
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontFamily: WarmPearlTypography.bodyFont,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: WarmPearlColors.inkPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
