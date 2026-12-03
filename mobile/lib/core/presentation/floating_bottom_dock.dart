import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'spotlight_search_overlay.dart';
import 'warm_pearl_tokens.dart';

/// Floating Bottom Liquid Glass Dock + Detached Spotlight Orb.
/// Implements Apple White-Dominant Liquid Glass 4 rules (Dual-Rim Border + Blur 24 + Accent Pill 12%).
class FloatingBottomDock extends StatelessWidget {
  const FloatingBottomDock({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    this.pendingCount = 0,
    this.unreadCount = 0,
  });

  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final int pendingCount;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          // 4-Tab Liquid Glass Dock Pill (Blur 24 + Dual-Rim Border)
          Expanded(
            child: Container(
              height: 62,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                boxShadow: WarmPearlShadows.dock,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(
                    sigmaX: WarmPearlBlurs.dock,
                    sigmaY: WarmPearlBlurs.dock,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x6BFFFFFF),
                          Color(0x33FFFFFF),
                        ],
                      ),
                      border: Border.all(
                        color: WarmPearlColors.outerHairline,
                        width: 1,
                      ),
                    ),
                    child: Stack(
                      children: [
                        // Inner Top Highlight (Dual-Rim Specular)
                        Positioned(
                          top: 0,
                          left: 20,
                          right: 20,
                          child: IgnorePointer(
                            child: Container(
                              height: 1,
                              color: WarmPearlColors.innerHighlight,
                            ),
                          ),
                        ),
                        // Sliding lens behind active tab (#007AFF at 12% opacity)
                        AnimatedAlign(
                          alignment: _calculateLensAlignment(selectedIndex),
                          duration: const Duration(milliseconds: 360),
                          curve: WarmPearlMotion.spring,
                          child: FractionallySizedBox(
                            widthFactor: 0.25,
                            heightFactor: 1.0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: WarmPearlColors.appleBlueSoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: WarmPearlColors.appleBlueBorder,
                                  width: 0.8,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 4 Tab buttons
                        Row(
                          children: [
                            _buildDockItem(
                              index: 0,
                              icon: Icons.feed_outlined,
                              activeIcon: Icons.feed_rounded,
                              label: 'Bảng tin',
                              badgeCount: unreadCount,
                            ),
                            _buildDockItem(
                              index: 1,
                              icon: Icons.school_outlined,
                              activeIcon: Icons.school_rounded,
                              label: 'Học phần',
                            ),
                            _buildDockItem(
                              index: 2,
                              icon: Icons.check_box_outlined,
                              activeIcon: Icons.check_box_rounded,
                              label: 'Hạn & Nhắc',
                              badgeCount: pendingCount,
                            ),
                            _buildDockItem(
                              index: 3,
                              icon: Icons.person_outline_rounded,
                              activeIcon: Icons.person_rounded,
                              label: 'Hồ sơ',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: 10),

          // Detached 62x62 Spotlight Glass Orb
          _SpotlightGlassOrb(
            onTap: () => openSpotlightSearch(context),
          ),
        ],
      ),
    );
  }

  Alignment _calculateLensAlignment(int index) {
    switch (index) {
      case 0:
        return const Alignment(-1.0, 0.0);
      case 1:
        return const Alignment(-0.333, 0.0);
      case 2:
        return const Alignment(0.333, 0.0);
      case 3:
      default:
        return const Alignment(1.0, 0.0);
    }
  }

  Widget _buildDockItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    int badgeCount = 0,
  }) {
    final isActive = selectedIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => onTabSelected(index),
        behavior: HitTestBehavior.opaque,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isActive ? activeIcon : icon,
                  size: 20,
                  color: isActive
                      ? WarmPearlColors.appleBlue
                      : WarmPearlColors.inkMuted,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: WarmPearlTypography.displayFont,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                    color: isActive
                        ? WarmPearlColors.appleBlue
                        : WarmPearlColors.inkMuted,
                  ),
                ),
              ],
            ),
            if (badgeCount > 0)
              Positioned(
                top: 2,
                right: 6,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 16),
                  height: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    gradient: WarmPearlGradients.coralButton,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: const [
                      BoxShadow(
                        color: WarmPearlColors.coralGlow,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badgeCount > 9 ? '9+' : '$badgeCount',
                    style: const TextStyle(
                      fontFamily: WarmPearlTypography.displayFont,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightGlassOrb extends StatefulWidget {
  const _SpotlightGlassOrb({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_SpotlightGlassOrb> createState() => _SpotlightGlassOrbState();
}

class _SpotlightGlassOrbState extends State<_SpotlightGlassOrb> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _isPressed ? 0.90 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: WarmPearlMotion.spring,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onTap,
        child: Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: WarmPearlShadows.dock,
          ),
          child: ClipOval(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(
                sigmaX: WarmPearlBlurs.dock,
                sigmaY: WarmPearlBlurs.dock,
              ),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x6BFFFFFF),
                      Color(0x33FFFFFF),
                    ],
                  ),
                  border: Border.all(
                    color: WarmPearlColors.outerHairline,
                    width: 1,
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.search_rounded,
                  size: 24,
                  color: WarmPearlColors.inkPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
