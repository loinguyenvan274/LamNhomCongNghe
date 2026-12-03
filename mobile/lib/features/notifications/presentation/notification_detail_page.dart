import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/presentation/ambient_background.dart';
import '../../../core/presentation/app_toast.dart';
import '../../../core/presentation/spotlight_search_overlay.dart';
import '../../../core/presentation/warm_pearl_tokens.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../reminds/presentation/add_reminder_modal.dart';
import '../domain/notification_item.dart';
import 'notification_providers.dart';

class NotificationDetailPage extends ConsumerStatefulWidget {
  const NotificationDetailPage({required this.notificationId, super.key});

  final dynamic notificationId;

  @override
  ConsumerState<NotificationDetailPage> createState() =>
      _NotificationDetailPageState();
}

class _NotificationDetailPageState
    extends ConsumerState<NotificationDetailPage> {
  bool _isTogglingRead = false;
  bool _autoMarkedRead = false;

  void _autoMarkReadIfNeeded(NotificationItem item) {
    if (_autoMarkedRead || item.isRead) return;
    _autoMarkedRead = true;

    final studentId = ref.read(authControllerProvider).session?.studentCode ?? '';
    if (studentId.isEmpty) return;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await ref.read(notificationRepositoryProvider).setReadStatus(
              item.id,
              isRead: true,
              studentId: studentId,
            );
        ref.invalidate(notificationDetailProvider(widget.notificationId));
        ref.invalidate(notificationFeedProvider);
      } catch (_) {}
    });
  }

  bool _isDownloadableFileUrl(String url, String title) {
    final lowerUrl = url.toLowerCase();
    final lowerTitle = title.toLowerCase();
    const fileExts = ['.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.zip', '.rar', '.7z', '.csv'];
    if (fileExts.any((ext) => lowerUrl.contains(ext) || lowerTitle.endsWith(ext))) {
      return true;
    }
    return lowerUrl.contains('export=download') ||
        lowerUrl.contains('/files/') ||
        lowerUrl.contains('/download');
  }

  String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&rarr;', '→')
        .replaceAll('&larr;', '←')
        .replaceAll('&harr;', '↔')
        .replaceAll('&ndash;', '–')
        .replaceAll('&mdash;', '—')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }

  List<String> _splitReadableParagraphs(String rawText) {
    var normalized = _decodeHtmlEntities(rawText)
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\t', ' ')
        .trim();

    if (normalized.isEmpty) return const [];

    // Break flattened portal phrases into clean readable paragraphs & list lines
    normalized = normalized
        .replaceAllMapped(
          RegExp(r'(Xem tại đây[:.]?)\s+(?=[A-ZĐÂĂÊÔƠƯ\d\-•])'),
          (m) => '${m[1]}\n',
        )
        .replaceAllMapped(
          RegExp(r'(?<=[.!?])\s{2,}(?=[A-ZĐÂĂÊÔƠƯ\d\-•])'),
          (_) => '\n',
        )
        .replaceAllMapped(
          RegExp(r'(?<=\d{4}|\.)\s+(?=(?:Danh sách|Sinh viên|Lưu ý|Ghi chú|Thời gian|Địa điểm|Hạn cuối|Mọi thắc mắc|Trân trọng|Đối tượng|Hình thức)\b)'),
          (_) => '\n',
        )
        .replaceAllMapped(
          RegExp(r'(?<=\S)\s+(?=(?:\d+\.\s+[A-ZĐÂĂÊÔƠƯ]|[•▪➢►]\s*))'),
          (_) => '\n',
        );

    return normalized
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'\s{2,}'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .toList();
  }

  Widget _buildFormattedBodyText(String rawText) {
    final lines = _splitReadableParagraphs(rawText);
    if (lines.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines.map((line) {
        final isBullet = line.startsWith('- ') ||
            line.startsWith('* ') ||
            line.startsWith('• ') ||
            line.startsWith('▪ ') ||
            line.startsWith('Danh sách ');

        if (line.startsWith('- ') ||
            line.startsWith('* ') ||
            line.startsWith('• ') ||
            line.startsWith('▪ ')) {
          final content = line.substring(2).trim();
          return _buildBulletRow(content);
        }

        if (isBullet) {
          return _buildBulletRow(line);
        }

        // Highlight lead-in label like "Lưu ý: ..." / "Thời gian: ..."
        final colonIdx = line.indexOf(':');
        if (colonIdx > 2 && colonIdx <= 36 && !line.startsWith('http')) {
          final prefix = line.substring(0, colonIdx + 1);
          final rest = line.substring(colonIdx + 1).trim();
          if (rest.isNotEmpty && !prefix.contains('://')) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SelectableText.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$prefix ',
                      style: const TextStyle(
                        fontFamily: WarmPearlTypography.displayFont,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.6,
                        color: WarmPearlColors.inkPrimary,
                      ),
                    ),
                    TextSpan(
                      text: rest,
                      style: const TextStyle(
                        fontFamily: WarmPearlTypography.bodyFont,
                        fontSize: 14,
                        height: 1.6,
                        color: WarmPearlColors.inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SelectableText(
            line,
            style: const TextStyle(
              fontFamily: WarmPearlTypography.bodyFont,
              fontSize: 14,
              height: 1.65,
              color: WarmPearlColors.inkPrimary,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildBulletRow(String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9, left: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 8, right: 9),
            child: Icon(
              Icons.circle,
              size: 5.5,
              color: WarmPearlColors.appleBlue,
            ),
          ),
          Expanded(
            child: SelectableText(
              content,
              style: const TextStyle(
                fontFamily: WarmPearlTypography.bodyFont,
                fontSize: 14,
                height: 1.6,
                color: WarmPearlColors.inkPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/notifications');
    }
  }

  Future<void> _openUrl(String urlString) async {
    final uri = Uri.tryParse(urlString);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        AppToast.showError(context, 'Không thể mở liên kết');
      }
    }
  }

  Future<void> _copyUrl(String urlString) async {
    await Clipboard.setData(ClipboardData(text: urlString));
    if (mounted) {
      AppToast.showSuccess(context, 'Đã sao chép liên kết bài viết');
    }
  }

  Future<void> _toggleRead(NotificationItem item) async {
    if (_isTogglingRead) return;
    setState(() => _isTogglingRead = true);

    final session = ref.read(authControllerProvider).session;
    final studentId = session?.studentCode ?? '';

    try {
      final newReadStatus = !item.isRead;
      await ref.read(notificationRepositoryProvider).setReadStatus(
            item.id,
            isRead: newReadStatus,
            studentId: studentId,
          );

      ref.invalidate(notificationDetailProvider(widget.notificationId));
      ref.invalidate(notificationFeedProvider);

      if (mounted) {
        AppToast.showSuccess(
          context,
          newReadStatus ? 'Đã đánh dấu là ĐÃ ĐỌC' : 'Đã đánh dấu là CHƯA ĐỌC',
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Lỗi cập nhật trạng thái đã đọc');
      }
    } finally {
      if (mounted) {
        setState(() => _isTogglingRead = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync =
        ref.watch(notificationDetailProvider(widget.notificationId));
    final session = ref.watch(authControllerProvider).session;

    return WarmPearlAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: detailAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: WarmPearlColors.coralFrom),
            ),
            error: (err, stack) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Không thể tải chi tiết thông báo',
                    style: TextStyle(
                      fontFamily: WarmPearlTypography.displayFont,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: WarmPearlColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () => _handleBack(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: WarmPearlColors.glassBorder),
                      ),
                      child: const Text('Quay lại'),
                    ),
                  ),
                ],
              ),
            ),
            data: (item) {
              _autoMarkReadIfNeeded(item);
              final isFb = item.sourceChannel == 'FB_CTSV' ||
                  item.sourceChannel == 'FB_TUVAN_SV' ||
                  (item.sourceUrl != null &&
                      item.sourceUrl!.contains('facebook.com'));

              final realUrl = item.sourceUrl?.trim().isNotEmpty == true
                  ? item.sourceUrl!.trim()
                  : (item.sourceChannel == 'FB_TUVAN_SV'
                      ? 'https://www.facebook.com/tuvansinhvien.dut'
                      : (item.sourceChannel == 'FB_CTSV'
                          ? 'https://www.facebook.com/ctsvdhbkdhdn'
                          : 'https://sv.dut.udn.vn'));

              return Stack(
                children: [
                  // Scrollable Body (scrolls underneath floating Liquid Glass top & bottom bars)
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 78, 16, 98),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      // Meta Badges Row
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isFb
                                  ? WarmPearlColors.fbSoft
                                  : WarmPearlColors.coralSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              item.sourceTitle,
                              style: TextStyle(
                                fontFamily: WarmPearlTypography.displayFont,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isFb
                                    ? WarmPearlColors.fbBlue
                                    : WarmPearlColors.coralInk,
                              ),
                            ),
                          ),
                          if (item.courseCode != null &&
                              item.courseCode!.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: WarmPearlColors.violetSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.courseCode!,
                                style: const TextStyle(
                                  fontFamily: WarmPearlTypography.displayFont,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: WarmPearlColors.violet,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            item.formattedPublishedAt,
                            style: const TextStyle(
                              fontFamily: WarmPearlTypography.bodyFont,
                              fontSize: 11,
                              color: WarmPearlColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Title
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontFamily: WarmPearlTypography.displayFont,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: WarmPearlColors.inkPrimary,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3-Button Action Bar
                      Row(
                        children: [
                          // Thêm nhắc nhở
                          Expanded(
                            flex: 3,
                            child: GestureDetector(
                              onTap: () => showAddReminderModal(
                                context,
                                ref,
                                item,
                                session,
                              ),
                              child: Container(
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: WarmPearlGradients.coralButton,
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: WarmPearlColors.coralGlow,
                                      blurRadius: 14,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: const [
                                    Icon(
                                      Icons.alarm_add_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Thêm nhắc nhở',
                                      style: TextStyle(
                                        fontFamily:
                                            WarmPearlTypography.displayFont,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Mở bài viết
                          Expanded(
                            flex: 3,
                            child: GestureDetector(
                              onTap: () => _openUrl(realUrl),
                              child: Container(
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: WarmPearlColors.glassBorderStrong,
                                  ),
                                  boxShadow: WarmPearlShadows.glassSm,
                                ),
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      isFb
                                          ? Icons.facebook_rounded
                                          : Icons.open_in_new_rounded,
                                      size: 16,
                                      color: isFb
                                          ? WarmPearlColors.fbBlue
                                          : WarmPearlColors.inkPrimary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isFb ? 'Xem Facebook' : 'Mở bài viết',
                                      style: TextStyle(
                                        fontFamily:
                                            WarmPearlTypography.displayFont,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: isFb
                                            ? WarmPearlColors.fbBlue
                                            : WarmPearlColors.inkPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Copy Link Icon Button
                          GestureDetector(
                            onTap: () => _copyUrl(realUrl),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.75),
                                border: Border.all(
                                  color: WarmPearlColors.glassBorderStrong,
                                ),
                                boxShadow: WarmPearlShadows.glassSm,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.copy_rounded,
                                size: 16,
                                color: WarmPearlColors.inkPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Content Box (#FFFFFF solid card on #F5F5F7)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: WarmPearlColors.contentCardBg,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: WarmPearlColors.outerHairline,
                            width: 1,
                          ),
                          boxShadow: WarmPearlShadows.glassSm,
                        ),
                        child: _buildFormattedBodyText(
                          item.content.isNotEmpty ? item.content : item.summary,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Attachments Section (Phân biệt Tệp tải về vs Liên kết Web)
                      if (item.attachments.isNotEmpty) ...[
                        const Text(
                          'Tệp đính kèm & Liên kết',
                          style: TextStyle(
                            fontFamily: WarmPearlTypography.displayFont,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: WarmPearlColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...item.attachments.map((att) {
                          final attMap = att is Map ? att : {};
                          final title =
                              attMap['title']?.toString() ?? 'Liên kết đính kèm';
                          final url = attMap['url']?.toString() ?? '';
                          final isFile = _isDownloadableFileUrl(url, title);

                          return GestureDetector(
                            onTap: () => _openUrl(url),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: WarmPearlColors.contentCardBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: WarmPearlColors.outerHairline,
                                ),
                                boxShadow: WarmPearlShadows.glassSm,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isFile
                                        ? Icons.description_rounded
                                        : Icons.link_rounded,
                                    size: 18,
                                    color: isFile
                                        ? WarmPearlColors.coralInk
                                        : WarmPearlColors.appleBlue,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily: WarmPearlTypography
                                                .displayFont,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: WarmPearlColors.inkPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isFile
                                              ? 'Tệp đính kèm • Nhấn để tải về'
                                              : 'Liên kết web • Mở trình duyệt',
                                          style: const TextStyle(
                                            fontFamily:
                                                WarmPearlTypography.bodyFont,
                                            fontSize: 10.5,
                                            color: WarmPearlColors.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    isFile
                                        ? Icons.download_rounded
                                        : Icons.open_in_new_rounded,
                                    size: 17,
                                    color: isFile
                                        ? WarmPearlColors.coralInk
                                        : WarmPearlColors.appleBlue,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 12),
                      ],

                      // Hashtags
                      if (item.tags.isNotEmpty) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: item.tags.map((tag) {
                            return GestureDetector(
                              onTap: () => openSpotlightSearch(
                                context,
                                initialQuery: tag,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: WarmPearlColors.coralSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: WarmPearlColors.coralBorder,
                                  ),
                                ),
                                child: Text(
                                  tag.startsWith('#') ? tag : '#$tag',
                                  style: const TextStyle(
                                    fontFamily: WarmPearlTypography.bodyFont,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: WarmPearlColors.coralInk,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),

                  // Floating 3-Capsule Liquid Glass Top Header
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                      child: Row(
                        children: [
                          // 1. Left: Independent Circular Glass Back Button
                          _DetailLiquidGlassCircleButton(
                            tooltip: 'Quay lại',
                            onTap: () => _handleBack(context),
                            child: const Icon(
                              Icons.chevron_left_rounded,
                              size: 24,
                              color: WarmPearlColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 2. Center: Title Pill / Header Capsule (Channel & Subtitle)
                          Expanded(
                            child: _DetailLiquidGlassCapsule(
                              height: 46,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isFb
                                          ? WarmPearlColors.fbBlue
                                          : WarmPearlColors.inkPrimary,
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      isFb
                                          ? Icons.facebook_rounded
                                          : Icons.campaign_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '# ${item.sourceTitle}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily:
                                                WarmPearlTypography.displayFont,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: WarmPearlColors.inkPrimary,
                                            height: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          '${item.formattedPublishedAt} • ${item.categoryName ?? "Thông báo"}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily:
                                                WarmPearlTypography.bodyFont,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: WarmPearlColors.inkMuted,
                                            height: 1.2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: item.isRead
                                          ? WarmPearlColors.mintBright
                                          : WarmPearlColors.appleBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 3. Right: Toolbar Item Group Capsule (Thêm nhắc nhở | Mở bài viết)
                          _DetailLiquidGlassCapsule(
                            height: 46,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Tooltip(
                                  message: 'Thêm nhắc nhở',
                                  child: GestureDetector(
                                    onTap: () => showAddReminderModal(
                                      context,
                                      ref,
                                      item,
                                      session,
                                    ),
                                    behavior: HitTestBehavior.opaque,
                                    child: const SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Icon(
                                        Icons.notification_add_outlined,
                                        size: 19,
                                        color: WarmPearlColors.inkPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 20,
                                  color: WarmPearlColors.glassDivider,
                                ),
                                Tooltip(
                                  message: isFb ? 'Xem Facebook' : 'Mở bài viết',
                                  child: GestureDetector(
                                    onTap: () => _openUrl(realUrl),
                                    behavior: HitTestBehavior.opaque,
                                    child: SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Icon(
                                        isFb
                                            ? Icons.facebook_rounded
                                            : Icons.open_in_new_rounded,
                                        size: 19,
                                        color: isFb
                                            ? WarmPearlColors.fbBlue
                                            : WarmPearlColors.inkPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Sticky Bottom Bar with Mark-Read Button
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      decoration: BoxDecoration(
                        gradient: WarmPearlGradients.stickyBarFade,
                      ),
                      child: GestureDetector(
                        onTap:
                            _isTogglingRead ? null : () => _toggleRead(item),
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: item.isRead
                                ? null
                                : WarmPearlGradients.slateMarkRead,
                            color: item.isRead
                                ? WarmPearlColors.mintSoft
                                : null,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: item.isRead
                                  ? WarmPearlColors.mintBorder
                                  : Colors.white.withValues(alpha: 0.3),
                            ),
                            boxShadow: item.isRead
                                ? null
                                : const [
                                    BoxShadow(
                                      color: Color(0x331E293B),
                                      blurRadius: 16,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                          ),
                          alignment: Alignment.center,
                          child: _isTogglingRead
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      item.isRead
                                          ? Icons.mark_email_unread_outlined
                                          : Icons.done_all_rounded,
                                      size: 18,
                                      color: item.isRead
                                          ? WarmPearlColors.mint
                                          : Colors.white,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      item.isRead
                                          ? 'Đánh dấu là chưa đọc'
                                          : 'Đánh dấu đã đọc',
                                      style: TextStyle(
                                        fontFamily:
                                            WarmPearlTypography.displayFont,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: item.isRead
                                            ? WarmPearlColors.mint
                                            : Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  ),
);
  }
}

class _DetailLiquidGlassCircleButton extends StatelessWidget {
  const _DetailLiquidGlassCircleButton({
    required this.onTap,
    required this.child,
    this.tooltip,
  });

  final VoidCallback onTap;
  final Widget child;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 46,
        height: 46,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: WarmPearlShadows.glassSm,
        ),
        child: ClipOval(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(
              sigmaX: WarmPearlBlurs.glass,
              sigmaY: WarmPearlBlurs.glass,
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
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
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: 1,
                    left: 8,
                    right: 8,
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
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(
        message: tooltip,
        child: button,
      );
    }
    return button;
  }
}

class _DetailLiquidGlassCapsule extends StatelessWidget {
  const _DetailLiquidGlassCapsule({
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
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: 0,
                  left: 16,
                  right: 16,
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
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
