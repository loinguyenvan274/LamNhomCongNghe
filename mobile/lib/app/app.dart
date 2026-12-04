import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/notifications/push_notification_service.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'router.dart';
import 'theme.dart';

class StudentNotificationApp extends ConsumerWidget {
  const StudentNotificationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (kIsWeb) return;
      final pushService = ref.read(pushNotificationServiceProvider);
      final prevCode = previous?.session?.studentCode;
      final nextCode = next.session?.studentCode;

      if (nextCode != null && nextCode.isNotEmpty && nextCode != prevCode) {
        unawaited(
          pushService.syncForStudent(nextCode).catchError((Object _) {}),
        );
        final pendingId = pushService.consumePendingNotificationId();
        if (pendingId != null && pendingId.isNotEmpty) {
          router.go('/notifications/$pendingId');
        }
      } else if (prevCode != null &&
          prevCode.isNotEmpty &&
          (nextCode == null || nextCode.isEmpty)) {
        unawaited(
          pushService.unregisterForStudent(prevCode).catchError((Object _) {}),
        );
      }
    });

    return MaterialApp.router(
      title: 'DUT Student Portal',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.light,
      routerConfig: router,
    );
  }
}
