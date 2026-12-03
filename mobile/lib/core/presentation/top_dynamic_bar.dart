import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/courses/presentation/enrolled_courses_screen.dart';
import '../../features/deadlines/presentation/deadlines_screen.dart';
import '../../features/notifications/presentation/follow_fanpage_sheet.dart';
import '../../features/notifications/presentation/notification_providers.dart';
import 'app_toast.dart';
import 'warm_pearl_tokens.dart';

/// Floating Top Dynamic Glass Pill (Warm Pearl Liquid Glass spec).
/// Displays student identity on the left and 3 quick action buttons on the right.
class TopDynamicBar extends ConsumerStatefulWidget {
  const TopDynamicBar({super.key});

  @override
  ConsumerState<TopDynamicBar> createState() => _TopDynamicBarState();
}

class _TopDynamicBarState extends ConsumerState<TopDynamicBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  Future<void> _handleSyncPortal() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    _spinController.repeat();

    try {
      final dio = ref.read(dioProvider);
      final studentCode =
          ref.read(authControllerProvider).session?.studentCode ?? '';

      await dio.post(
        '/api/v1/dut/sync-courses',
        data: {'student_id': studentCode},
      );
      try {
        await dio.post('/api/v1/crawler/trigger');
      } catch (_) {}

      // Invalidate providers to reload fresh data
      ref.invalidate(enrolledCoursesProvider);
      ref.invalidate(notificationFeedProvider);
      ref.invalidate(deadlinesListProvider);

      if (mounted) {
        AppToast.showSuccess(
          context,
          'Đã đồng bộ dữ liệu mới nhất từ sv.dut.udn.vn',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'Không thể kết nối cổng sv.dut.udn.vn để đồng bộ',
        );
      }
    } finally {
      if (mounted) {
        _spinController.stop();
        _spinController.reset();
        setState(() => _isSyncing = false);
      }
    }
  }

  void _openFollowFanpage() {
    showFollowFanpageSheet(context);
  }

  void _openSettings() {
    context.go('/profile?tab=settings');
  }

  void _openProfileInfo() {
    context.go('/profile?tab=info');
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).session;
    final fullName = session?.fullName.isNotEmpty == true
        ? session!.fullName
        : 'Sinh viên DUT';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Left: Compact Identity Pill (Avatar + Name only)
          Flexible(
            child: GestureDetector(
              onTap: _openProfileInfo,
              behavior: HitTestBehavior.opaque,
              child: _TopGlassCapsule(
                height: 46,
                padding: const EdgeInsets.fromLTRB(5, 5, 13, 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Student Avatar (34x34 circular)
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFDBEAFE),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: ClipOval(
                        child: session?.avatarUrl != null &&
                                session!.avatarUrl!.isNotEmpty
                            ? Image.network(
                                session.avatarUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildAvatarFallback(fullName),
                              )
                            : _buildAvatarFallback(fullName),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: WarmPearlTypography.displayFont,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: WarmPearlColors.inkPrimary,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: WarmPearlColors.mintBright,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x3310B981),
                            blurRadius: 3,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 10),

          // Right: Floating Toolbar Item Group Capsule (Link | Sync | Settings)
          _TopGlassCapsule(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ToolbarIconButton(
                  tooltip: 'Theo dõi Fanpage Facebook',
                  onTap: _openFollowFanpage,
                  child: const Icon(
                    Icons.link_rounded,
                    size: 18,
                    color: WarmPearlColors.fbBlue,
                  ),
                ),
                Container(
                  width: 1,
                  height: 18,
                  color: WarmPearlColors.glassDivider,
                ),
                _ToolbarIconButton(
                  tooltip: 'Đồng bộ cổng trường',
                  onTap: _handleSyncPortal,
                  child: AnimatedBuilder(
                    animation: _spinController,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _spinController.value * 2 * math.pi,
                        child: child,
                      );
                    },
                    child: const Icon(
                      Icons.sync_rounded,
                      size: 18,
                      color: WarmPearlColors.mint,
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 18,
                  color: WarmPearlColors.glassDivider,
                ),
                _ToolbarIconButton(
                  tooltip: 'Cài đặt & Đồng bộ',
                  onTap: _openSettings,
                  child: const Icon(
                    Icons.settings_outlined,
                    size: 18,
                    color: WarmPearlColors.inkPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarFallback(String name) {
    final initials = name.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join();
    return Center(
      child: Text(
        initials.isNotEmpty ? initials.toUpperCase() : 'SV',
        style: const TextStyle(
          fontFamily: WarmPearlTypography.displayFont,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF1E40AF),
        ),
      ),
    );
  }
}

class _TopGlassCapsule extends StatelessWidget {
  const _TopGlassCapsule({
    required this.child,
    this.height = 46,
    this.padding,
  });

  final Widget child;
  final double height;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: WarmPearlShadows.glassSm,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(
            sigmaX: WarmPearlBlurs.glass,
            sigmaY: WarmPearlBlurs.glass,
          ),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xB8FFFFFF),
                  Color(0x78FFFFFF),
                ],
              ),
              border: Border.all(
                color: WarmPearlColors.outerHairline,
                width: 1,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: 0,
                  left: 14,
                  right: 14,
                  child: IgnorePointer(
                    child: Container(
                      height: 1.2,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0),
                            WarmPearlColors.innerHighlight,
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatefulWidget {
  const _ToolbarIconButton({
    required this.onTap,
    required this.child,
    this.tooltip,
  });

  final VoidCallback onTap;
  final Widget child;
  final String? tooltip;

  @override
  State<_ToolbarIconButton> createState() => _ToolbarIconButtonState();
}

class _ToolbarIconButtonState extends State<_ToolbarIconButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final btn = AnimatedScale(
      scale: _isPressed ? 0.88 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: WarmPearlMotion.spring,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(child: widget.child),
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: btn);
    }
    return btn;
  }
}
