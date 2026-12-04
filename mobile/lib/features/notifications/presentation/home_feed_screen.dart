import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../core/presentation/app_toast.dart';
import '../../../core/presentation/empty_glass_card.dart';
import '../../../core/presentation/warm_pearl_tokens.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../reminds/presentation/add_reminder_modal.dart';
import '../domain/notification_item.dart';
import 'follow_fanpage_sheet.dart';
import 'notification_providers.dart';

class HomeFeedScreen extends ConsumerStatefulWidget {
  const HomeFeedScreen({super.key});

  @override
  ConsumerState<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends ConsumerState<HomeFeedScreen> {
  bool _isConfirmingAck = false;
  bool _isMarkingAllRead = false;
  bool _isLoadingMore = false;
  int _loadedPage = 1;
  bool _hasMoreExtra = false;
  final List<NotificationItem> _extraItems = [];

  void _resetPagination() {
    _loadedPage = 1;
    _hasMoreExtra = false;
    _extraItems.clear();
  }

  final List<Map<String, String>> _channelFilters = const [
    {'code': 'ALL', 'label': 'Tất cả'},
    {'code': 'DUT_COURSE_CLASS', 'label': '📚 Lớp học phần'},
    {'code': 'DUT_TRAINING', 'label': '🎓 Đào tạo'},
    {'code': 'DUT_TUITION_FEE', 'label': '💰 Học phí, lệ phí'},
    {'code': 'DUT_TESTING_QA', 'label': '📝 Khảo thí & ĐBCL'},
    {'code': 'DUT_STUDENT_AFFAIRS', 'label': '🤝 Công tác SV'},
    {'code': 'DUT_GENERAL', 'label': '📢 Thông báo chung'},
    {'code': 'DUT_REGULATIONS', 'label': '⚖️ Quy chế'},
    {'code': 'FB_CTSV', 'label': '🔵 Fanpage CTSV'},
    {'code': 'FB_TUVAN_SV', 'label': '💬 Tư vấn SV'},
  ];

  final List<Map<String, String>> _topicFilters = const [
    {'code': 'ACADEMIC', 'label': '📖 Học tập'},
    {'code': 'GRADE', 'label': '📊 Điểm số'},
    {'code': 'ADMINISTRATIVE', 'label': '📑 Hành chính'},
    {'code': 'EVENT', 'label': '🎉 Hoạt động sự kiện'},
    {'code': 'CAREER', 'label': '💼 Nghề nghiệp'},
    {'code': 'SCHOLARSHIP', 'label': '🎓 Học bổng'},
  ];

  List<Map<String, dynamic>> _extractCustomFollowed(
    List<Map<String, dynamic>> list,
  ) {
    return list.where((p) {
      final url = (p['page_url'] ?? '').toString();
      return !url.contains('ctsvdhbkdhdn') &&
          !url.contains('tuvansinhvien.dut');
    }).toList();
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        AppToast.showError(context, 'Không thể mở liên kết');
      }
    }
  }

  Future<void> _copyUrl(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      AppToast.showSuccess(context, 'Đã sao chép liên kết vào bộ nhớ tạm');
    }
  }

  Future<void> _handleAcknowledge(NotificationItem item) async {
    final session = ref.read(authControllerProvider).session;
    final studentId = session?.studentCode ?? '';
    if (studentId.isEmpty) return;

    setState(() => _isConfirmingAck = true);

    try {
      await ref
          .read(notificationRepositoryProvider)
          .acknowledgeNotification(item.id, studentId: studentId);

      await ref
          .read(notificationRepositoryProvider)
          .setReadStatus(item.id, isRead: true, studentId: studentId);

      ref.invalidate(notificationFeedProvider);

      if (mounted) {
        AppToast.showSuccess(
          context,
          'Đã xác nhận nhận thông báo khẩn cấp thành công',
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Lỗi khi gửi xác nhận đã đọc');
      }
    } finally {
      if (mounted) {
        setState(() => _isConfirmingAck = false);
      }
    }
  }

  Future<void> _handleMarkAllRead() async {
    if (_isMarkingAllRead) return;
    final studentId = ref.read(authControllerProvider).session?.studentCode ?? '';
    if (studentId.isEmpty) return;

    setState(() => _isMarkingAllRead = true);
    try {
      await ref.read(notificationRepositoryProvider).markAllAsRead(studentId: studentId);
      if (mounted) {
        setState(() {
          _resetPagination();
        });
        ref.invalidate(notificationFeedProvider);
        AppToast.showSuccess(context, 'Đã đánh dấu tất cả thông báo là đã đọc');
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Lỗi khi đánh dấu tất cả đã đọc');
      }
    } finally {
      if (mounted) {
        setState(() => _isMarkingAllRead = false);
      }
    }
  }

  Future<void> _loadMoreNotifications() async {
    if (_isLoadingMore) return;
    final studentId = ref.read(authControllerProvider).session?.studentCode ?? '';
    if (studentId.isEmpty) return;

    final selectedSources = ref.read(selectedSourcesProvider);
    final selectedTopics = ref.read(selectedTopicCategoriesProvider);
    final isPersonalizedFilter = ref.read(personalizedFilterProvider);
    final session = ref.read(authControllerProvider).session;
    final userTopics = ref.read(studentInterestedTopicsProvider).asData?.value ??
        normalizeTopicCodes(session?.interestedTopics ?? const []);
    final readStatus = ref.read(readStatusFilterProvider);
    final readStatusParam = switch (readStatus) {
      ReadStatusFilter.all => 'ALL',
      ReadStatusFilter.unread => 'UNREAD',
      ReadStatusFilter.read => 'READ',
    };

    final String categoriesParam;
    if (isPersonalizedFilter) {
      categoriesParam =
          userTopics.isEmpty ? '__NONE__' : userTopics.join(',');
    } else if (selectedTopics.isNotEmpty) {
      categoriesParam = selectedTopics.join(',');
    } else {
      categoriesParam = 'ALL';
    }

    setState(() => _isLoadingMore = true);
    try {
      final nextPage = _loadedPage + 1;
      final pageRes = await ref.read(notificationRepositoryProvider).fetchNotifications(
            studentId: studentId,
            sourceChannel:
                selectedSources.isEmpty ? null : selectedSources.join(','),
            categories: categoriesParam,
            readStatus: readStatusParam,
            page: nextPage,
            limit: 20,
          );
      if (mounted) {
        setState(() {
          _loadedPage = nextPage;
          _hasMoreExtra = pageRes.hasMore;
          _extraItems.addAll(pageRes.items);
        });
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Không thể tải thêm thông báo');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  Future<void> _toggleReadQuick(NotificationItem item) async {
    final studentId = ref.read(authControllerProvider).session?.studentCode ?? '';
    if (studentId.isEmpty) return;

    final nextRead = !item.isRead;
    try {
      await ref.read(notificationRepositoryProvider).setReadStatus(
            item.id,
            isRead: nextRead,
            studentId: studentId,
          );
      ref.invalidate(notificationFeedProvider);
      if (mounted) {
        AppToast.showSuccess(
          context,
          nextRead ? 'Đã đánh dấu đã đọc' : 'Đã đánh dấu chưa đọc',
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Không thể cập nhật trạng thái đọc');
      }
    }
  }

  String _toSentenceCase(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;

    var upperCount = 0;
    var lowerCount = 0;
    for (final rune in trimmed.runes) {
      final ch = String.fromCharCode(rune);
      final upper = ch.toUpperCase();
      final lower = ch.toLowerCase();
      if (upper != lower) {
        if (ch == upper) {
          upperCount++;
        } else {
          lowerCount++;
        }
      }
    }

    // Preserve mixed-case titles unless predominantly ALL CAPS
    if (upperCount <= lowerCount * 1.5 || upperCount < 4) {
      return trimmed;
    }

    var text = trimmed.toLowerCase();

    // Capitalize first alphabetic character (even after [, (, ", whitespace)
    final firstLetterIdx = text.indexOf(RegExp(r'[a-zà-ỹ]'));
    if (firstLetterIdx != -1) {
      text = text.substring(0, firstLetterIdx) +
          text[firstLetterIdx].toUpperCase() +
          text.substring(firstLetterIdx + 1);
    }

    // Preserve common DUT acronyms & semester/course tokens cleanly
    text = text
        .replaceAllMapped(
          RegExp(r'\b(dut|ctsv|sv|đhbk|đhđn|cntt|toeic|ielts|vstep|bđcl|gdqp|gdđh|clb|ktx)\b'),
          (m) => m[1]!.toUpperCase(),
        )
        .replaceAll('đt&bđcl', 'ĐT&BĐCL')
        .replaceAllMapped(
          RegExp(r'\bhk([123]|i{1,3})\b'),
          (m) => 'HK${m[1]!.toUpperCase()}',
        )
        .replaceAllMapped(
          RegExp(r'\b([a-z]{2,4}\d{3,4})\b'),
          (m) => m[1]!.toUpperCase(),
        );

    return text;
  }

  @override
  Widget build(BuildContext context) {
    final selectedSources = ref.watch(selectedSourcesProvider);
    final selectedTopics = ref.watch(selectedTopicCategoriesProvider);
    final isPersonalizedFilter = ref.watch(personalizedFilterProvider);
    final readStatusFilter = ref.watch(readStatusFilterProvider);
    final courseFilter = ref.watch(selectedCourseFilterProvider);
    final feedAsync = ref.watch(notificationFeedProvider);
    final session = ref.watch(authControllerProvider).session;
    final followedRaw = ref.watch(followedFanpagesProvider).asData?.value ?? [];
    final customFollowedPages = _extractCustomFollowed(followedRaw);
    final userTopics = ref.watch(studentInterestedTopicsProvider).asData?.value ??
        normalizeTopicCodes(session?.interestedTopics ?? const []);

    final urgentNotif = ref.watch(urgentNotificationProvider);

    return RefreshIndicator(
      edgeOffset: 72,
      onRefresh: () async {
        try {
          await ref.read(dioProvider).post('/api/v1/crawler/trigger');
        } catch (_) {}
        if (mounted) setState(_resetPagination);
        ref.invalidate(followedFanpagesProvider);
        ref.invalidate(studentInterestedTopicsProvider);
        ref.invalidate(notificationFeedProvider);
      },
      color: WarmPearlColors.appleBlue,
      backgroundColor: Colors.white,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(14, 72, 14, 120),
        children: [
          // 1. CONDITIONAL URGENT ALERT CARD (Only when real emergency exists)
          if (urgentNotif != null) ...[
            _buildUrgentAlertCard(urgentNotif),
            const SizedBox(height: 12),
          ],

          // 2. SINGLE-ROW COMPACT FILTER BAR (Tất cả + Multi-Select Source Picker + Filter Funnel)
          _buildSingleRowFilterBar(
            selectedSources: selectedSources,
            selectedTopics: selectedTopics,
            isPersonalizedFilter: isPersonalizedFilter,
            readStatusFilter: readStatusFilter,
            courseFilter: courseFilter,
            customFollowedPages: customFollowedPages,
          ),
          const SizedBox(height: 12),

          // 4. ANNOUNCEMENT FEED CARDS / EMPTY STATE
          feedAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: CircularProgressIndicator(color: WarmPearlColors.appleBlue),
              ),
            ),
            error: (err, stack) => EmptyGlassCard(
              icon: Icons.error_outline_rounded,
              title: 'Lỗi tải bảng tin',
              description: 'Vui lòng kiểm tra kết nối mạng và thử lại.',
              actionLabel: 'Tải lại',
              onAction: () {
                setState(_resetPagination);
                ref.invalidate(notificationFeedProvider);
              },
            ),
            data: (page) {
              final seenIds = <String>{};
              var items = <NotificationItem>[];
              for (final it in [...page.items, ..._extraItems]) {
                if (seenIds.add(it.id.toString())) {
                  items.add(it);
                }
              }

              // Ensure feed cards always display strictly newest -> oldest by publishedAt
              final indexMap = <String, int>{};
              for (var i = 0; i < items.length; i++) {
                indexMap[items[i].id.toString()] = i;
              }
              items.sort((a, b) {
                final timeCmp = b.publishedAt.compareTo(a.publishedAt);
                if (timeCmp != 0) return timeCmp;
                return (indexMap[a.id.toString()] ?? 0).compareTo(
                  indexMap[b.id.toString()] ?? 0,
                );
              });

              // Apply personalized or manual topic filters
              final activeTopicFilterSet = isPersonalizedFilter
                  ? userTopics.map((e) => e.toUpperCase()).toSet()
                  : selectedTopics;

              if (isPersonalizedFilter || activeTopicFilterSet.isNotEmpty) {
                items = items.where((item) {
                  if (activeTopicFilterSet.isEmpty) return false;
                  final cat = (item.category ?? '').toUpperCase();
                  final catCode = (item.categoryCode ?? '').toUpperCase();
                  return (cat.isNotEmpty && activeTopicFilterSet.contains(cat)) ||
                      (catCode.isNotEmpty &&
                          activeTopicFilterSet.contains(catCode));
                }).toList();
              }

              // Apply course filter
              if (courseFilter != null) {
                items = items.where((item) {
                  return item.courseCode != null &&
                      item.courseCode!.toLowerCase() ==
                          courseFilter.courseCode.toLowerCase();
                }).toList();
              }

              if (items.isEmpty) {
                return EmptyGlassCard(
                  icon: Icons.filter_alt_off_rounded,
                  title: 'Không có thông báo phù hợp',
                  description: isPersonalizedFilter && userTopics.isEmpty
                      ? 'Bạn chưa chọn chủ đề quan tâm nào trong mục Cài đặt.'
                      : 'Không tìm thấy thông báo nào trong danh mục hoặc bộ lọc hiện tại.',
                  actionLabel: 'Xem tất cả thông báo',
                  onAction: () {
                    setState(_resetPagination);
                    ref.read(selectedSourcesProvider.notifier).clear();
                    ref.read(selectedTopicCategoriesProvider.notifier).clear();
                    ref.read(personalizedFilterProvider.notifier).setEnabled(false);
                    ref.read(selectedCourseFilterProvider.notifier).clear();
                    ref.read(readStatusFilterProvider.notifier).setFilter(ReadStatusFilter.all);
                  },
                );
              }

              final canLoadMore = _loadedPage > 1 ? _hasMoreExtra : page.hasMore;

              return Column(
                children: [
                  ...items.map((item) => _buildFeedCard(item, session)),
                  if (canLoadMore) ...[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: _isLoadingMore ? null : _loadMoreNotifications,
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: WarmPearlColors.contentCardBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: WarmPearlColors.outerHairlineStrong),
                          boxShadow: WarmPearlShadows.glassSm,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_isLoadingMore)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: WarmPearlColors.appleBlue,
                                ),
                              )
                            else
                              const Icon(
                                Icons.expand_more_rounded,
                                size: 18,
                                color: WarmPearlColors.appleBlue,
                              ),
                            const SizedBox(width: 6),
                            Text(
                              _isLoadingMore ? 'Đang tải thêm...' : 'Tải thêm thông báo cũ',
                              style: const TextStyle(
                                fontFamily: WarmPearlTypography.displayFont,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: WarmPearlColors.appleBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildUrgentAlertCard(NotificationItem item) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: WarmPearlColors.urgentCardSurface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: WarmPearlColors.urgentCardBorder,
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1CFF5A36),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: const [
              Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: WarmPearlColors.coralInk,
              ),
              SizedBox(width: 6),
              Text(
                'CẢNH BÁO KHẨN CẤP / LỊCH NGHỈ BÙ',
                style: TextStyle(
                  fontFamily: WarmPearlTypography.displayFont,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                  color: WarmPearlColors.coralInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => context.push('/notifications/${item.id}'),
            child: Text(
              item.title,
              style: const TextStyle(
                fontFamily: WarmPearlTypography.displayFont,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: WarmPearlColors.inkPrimary,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _isConfirmingAck ? null : () => _handleAcknowledge(item),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                gradient: WarmPearlGradients.coralButton,
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: WarmPearlColors.coralGlow,
                    blurRadius: 16,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: _isConfirmingAck
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Xác nhận đã đọc (Read Receipt)',
                      style: TextStyle(
                        fontFamily: WarmPearlTypography.displayFont,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  String _resolveSourceButtonLabel(
    Set<String> selectedSources,
    List<Map<String, dynamic>> customFollowedPages,
  ) {
    if (selectedSources.isEmpty) {
      return 'Chọn nguồn';
    }
    if (selectedSources.length == 1) {
      final code = selectedSources.first;
      for (final ch in _channelFilters) {
        if (ch['code'] == code) return ch['label'] ?? code;
      }
      for (final page in customFollowedPages) {
        final pageCode =
            (page['channel_code']?.toString().isNotEmpty == true)
                ? page['channel_code'].toString()
                : (page['page_url']?.toString() ?? '');
        if (pageCode == code ||
            page['page_url']?.toString() == code ||
            page['channel_code']?.toString() == code) {
          return '🔵 ${page['page_name'] ?? 'Fanpage'}';
        }
      }
      return code;
    }
    return 'Nguồn tin (${selectedSources.length})';
  }

  Widget _buildSingleRowFilterBar({
    required Set<String> selectedSources,
    required Set<String> selectedTopics,
    required bool isPersonalizedFilter,
    required ReadStatusFilter readStatusFilter,
    required dynamic courseFilter,
    required List<Map<String, dynamic>> customFollowedPages,
  }) {
    final activeFilterCount = (readStatusFilter != ReadStatusFilter.all ? 1 : 0) +
        (isPersonalizedFilter ? 1 : selectedTopics.length) +
        (courseFilter != null ? 1 : 0);
    final isAllSelected = selectedSources.isEmpty;
    final hasSourcesSelected = selectedSources.isNotEmpty;

    return Row(
      children: [
        // Left: "Tất cả" + Multi-Select Source Picker Pill
        Expanded(
          child: Row(
            children: [
              // 1. "Tất cả" quick reset pill (no star icon, no count badge)
              GestureDetector(
                onTap: () {
                  if (isAllSelected) return;
                  setState(_resetPagination);
                  ref.read(selectedSourcesProvider.notifier).clear();
                },
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: isAllSelected
                        ? WarmPearlColors.appleBlue
                        : WarmPearlColors.contentCardBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isAllSelected
                          ? WarmPearlColors.appleBlue
                          : WarmPearlColors.outerHairline,
                    ),
                    boxShadow: WarmPearlShadows.glassSm,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Tất cả',
                    style: TextStyle(
                      fontFamily: WarmPearlTypography.bodyFont,
                      fontSize: 12.5,
                      fontWeight:
                          isAllSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isAllSelected
                          ? Colors.white
                          : WarmPearlColors.inkSecondary,
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // 2. Multi-Select Source Picker Pill (Lớp chọn nguồn + Theo dõi Fanpage)
              Flexible(
                child: GestureDetector(
                  onTap: () => _openSourcePickerSheet(context),
                  child: Container(
                    height: 36,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: WarmPearlShadows.glassSm,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            gradient: hasSourcesSelected
                                ? null
                                : const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x6BFFFFFF),
                                      Color(0x33FFFFFF),
                                    ],
                                  ),
                            color: hasSourcesSelected
                                ? WarmPearlColors.appleBlueSoft
                                : null,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: hasSourcesSelected
                                  ? WarmPearlColors.appleBlueBorder
                                  : WarmPearlColors.outerHairline,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.layers_outlined,
                                size: 15,
                                color: hasSourcesSelected
                                    ? WarmPearlColors.appleBlue
                                    : WarmPearlColors.inkSecondary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _resolveSourceButtonLabel(
                                    selectedSources,
                                    customFollowedPages,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: WarmPearlTypography.bodyFont,
                                    fontSize: 12.5,
                                    fontWeight: hasSourcesSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: hasSourcesSelected
                                        ? WarmPearlColors.appleBlue
                                        : WarmPearlColors.inkPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: hasSourcesSelected
                                    ? WarmPearlColors.appleBlue
                                    : WarmPearlColors.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        // 3. Right Pinned Unified Filter Funnel Button
        Tooltip(
          message: 'Bộ lọc nâng cao (Trạng thái & Loại tin)',
          child: GestureDetector(
            onTap: () => _openFilterSheet(context),
            child: Container(
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                boxShadow: WarmPearlShadows.glassSm,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: activeFilterCount > 0 ? 11 : 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: activeFilterCount > 0
                          ? null
                          : const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x6BFFFFFF),
                                Color(0x33FFFFFF),
                              ],
                            ),
                      color: activeFilterCount > 0
                          ? WarmPearlColors.appleBlueSoft
                          : null,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: activeFilterCount > 0
                            ? WarmPearlColors.appleBlueBorder
                            : WarmPearlColors.outerHairline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: activeFilterCount > 0
                              ? WarmPearlColors.appleBlue
                              : WarmPearlColors.inkPrimary,
                        ),
                        if (activeFilterCount > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            '$activeFilterCount',
                            style: const TextStyle(
                              fontFamily: WarmPearlTypography.displayFont,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: WarmPearlColors.appleBlue,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _openSourcePickerSheet(BuildContext context) {
    final schoolChannels =
        _channelFilters.where((ch) => ch['code'] != 'ALL').toList();

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Consumer(
              builder: (context, sheetRef, _) {
                final selectedSources = sheetRef.watch(selectedSourcesProvider);
                final followedRaw =
                    sheetRef.watch(followedFanpagesProvider).asData?.value ?? [];
                final customFollowedPages = _extractCustomFollowed(followedRaw);
                final maxSheetHeight = MediaQuery.of(context).size.height * 0.78;

            return ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(
                  sigmaX: WarmPearlBlurs.sheet,
                  sigmaY: WarmPearlBlurs.sheet,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxSheetHeight),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
                    decoration: const BoxDecoration(
                      color: WarmPearlColors.sheetBg,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(28)),
                      border: Border(
                        top: BorderSide(color: WarmPearlColors.outerHairline),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: WarmPearlColors.sheetHandle,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: const [
                                  Text(
                                    'Chọn nguồn thông báo',
                                    style: TextStyle(
                                      fontFamily:
                                          WarmPearlTypography.displayFont,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: WarmPearlColors.inkPrimary,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Có thể chọn nhiều nguồn cùng lúc',
                                    style: TextStyle(
                                      fontFamily: WarmPearlTypography.bodyFont,
                                      fontSize: 12,
                                      color: WarmPearlColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (selectedSources.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  setState(_resetPagination);
                                  sheetRef
                                      .read(selectedSourcesProvider.notifier)
                                      .clear();
                                },
                                child: Text(
                                  'Chọn tất cả (${selectedSources.length})',
                                  style: const TextStyle(
                                    fontFamily: WarmPearlTypography.displayFont,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: WarmPearlColors.appleBlue,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        Flexible(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Cổng sv.dut.udn.vn & Kênh mặc định',
                                  style: TextStyle(
                                    fontFamily: WarmPearlTypography.displayFont,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: WarmPearlColors.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: schoolChannels.map((ch) {
                                    final code = ch['code']!;
                                    final isSelected =
                                        selectedSources.contains(code);
                                    return GestureDetector(
                                      onTap: () {
                                        setState(_resetPagination);
                                        sheetRef
                                            .read(
                                              selectedSourcesProvider.notifier,
                                            )
                                            .toggle(code);
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? WarmPearlColors.appleBlueSoft
                                              : WarmPearlColors.contentCardBg,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: Border.all(
                                            color: isSelected
                                                ? WarmPearlColors.appleBlueBorder
                                                : WarmPearlColors.outerHairline,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              ch['label']!,
                                              style: TextStyle(
                                                fontFamily:
                                                    WarmPearlTypography.bodyFont,
                                                fontSize: 12.5,
                                                fontWeight: isSelected
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isSelected
                                                    ? WarmPearlColors.appleBlue
                                                    : WarmPearlColors
                                                        .inkPrimary,
                                              ),
                                            ),
                                            if (isSelected) ...[
                                              const SizedBox(width: 5),
                                              const Icon(
                                                Icons.check_circle_rounded,
                                                size: 14,
                                                color:
                                                    WarmPearlColors.appleBlue,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 18),

                                const Text(
                                  'Fanpage Facebook đang theo dõi',
                                  style: TextStyle(
                                    fontFamily: WarmPearlTypography.displayFont,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: WarmPearlColors.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (customFollowedPages.isNotEmpty) ...[
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: customFollowedPages.map((page) {
                                      final pageCode = (page['channel_code']
                                                  ?.toString()
                                                  .isNotEmpty ==
                                              true)
                                          ? page['channel_code'].toString()
                                          : (page['page_url']?.toString() ??
                                              '');
                                      final pageName =
                                          page['page_name']?.toString() ??
                                              'Fanpage';
                                      final isSelected =
                                          selectedSources.contains(pageCode);

                                      return GestureDetector(
                                        onTap: () {
                                          setState(_resetPagination);
                                          sheetRef
                                              .read(
                                                selectedSourcesProvider
                                                    .notifier,
                                              )
                                              .toggle(pageCode);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? WarmPearlColors.fbSoft
                                                : WarmPearlColors.contentCardBg,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: isSelected
                                                  ? WarmPearlColors.fbBlue
                                                  : WarmPearlColors
                                                      .outerHairline,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '🔵 $pageName',
                                                style: TextStyle(
                                                  fontFamily:
                                                      WarmPearlTypography
                                                          .bodyFont,
                                                  fontSize: 12.5,
                                                  fontWeight: isSelected
                                                      ? FontWeight.w700
                                                      : FontWeight.w600,
                                                  color: isSelected
                                                      ? WarmPearlColors.fbBlue
                                                      : WarmPearlColors
                                                          .inkPrimary,
                                                ),
                                              ),
                                              if (isSelected) ...[
                                                const SizedBox(width: 5),
                                                const Icon(
                                                  Icons.check_circle_rounded,
                                                  size: 14,
                                                  color: WarmPearlColors.fbBlue,
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 10),
                                ],

                                // Add / Manage Fanpage Link directly inside Source Picker
                                GestureDetector(
                                  onTap: () async {
                                    await showFollowFanpageSheet(context);
                                    sheetRef.invalidate(followedFanpagesProvider);
                                    sheetRef.invalidate(notificationFeedProvider);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: WarmPearlColors.fbPillBg,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: WarmPearlColors.fbPillBorder,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: WarmPearlColors.fbSoft,
                                          ),
                                          alignment: Alignment.center,
                                          child: const Icon(
                                            Icons.add_link_rounded,
                                            size: 18,
                                            color: WarmPearlColors.fbBlue,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        const Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Theo dõi / Quản lý link Fanpage',
                                                style: TextStyle(
                                                  fontFamily:
                                                      WarmPearlTypography
                                                          .displayFont,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: WarmPearlColors.fbBlue,
                                                ),
                                              ),
                                              SizedBox(height: 1),
                                              Text(
                                                'Thêm link Fanpage khoa, CLB để tự động thu thập tin',
                                                style: TextStyle(
                                                  fontFamily:
                                                      WarmPearlTypography
                                                          .bodyFont,
                                                  fontSize: 11,
                                                  color: WarmPearlColors
                                                      .inkSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 20,
                                          color: WarmPearlColors.fbBlue,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: () => Navigator.of(sheetCtx).pop(),
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: WarmPearlColors.appleBlue,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              selectedSources.isEmpty
                                  ? 'Xem tất cả nguồn'
                                  : 'Áp dụng (${selectedSources.length} nguồn)',
                              style: const TextStyle(
                                fontFamily: WarmPearlTypography.displayFont,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
              },
            ),
          ),
        );
      },
    );
  }

  void _openFilterSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Consumer(
          builder: (context, sheetRef, _) {
            final readStatusFilter = sheetRef.watch(readStatusFilterProvider);
            final selectedTopics =
                sheetRef.watch(selectedTopicCategoriesProvider);
            final isPersonalizedFilter =
                sheetRef.watch(personalizedFilterProvider);
            final session = sheetRef.watch(authControllerProvider).session;
            final userTopics =
                sheetRef.watch(studentInterestedTopicsProvider).asData?.value ??
                    normalizeTopicCodes(session?.interestedTopics ?? const []);
            final courseFilter = sheetRef.watch(selectedCourseFilterProvider);
            final unreadCount = sheetRef.watch(unreadNotificationsCountProvider);

            final hasAnyFilter = readStatusFilter != ReadStatusFilter.all ||
                selectedTopics.isNotEmpty ||
                isPersonalizedFilter ||
                courseFilter != null;

            return ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(
                  sigmaX: WarmPearlBlurs.sheet,
                  sigmaY: WarmPearlBlurs.sheet,
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                  decoration: const BoxDecoration(
                    color: WarmPearlColors.sheetBg,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border(
                      top: BorderSide(color: WarmPearlColors.outerHairline),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: WarmPearlColors.sheetHandle,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Text(
                            'Bộ lọc thông báo',
                            style: TextStyle(
                              fontFamily: WarmPearlTypography.displayFont,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: WarmPearlColors.inkPrimary,
                            ),
                          ),
                          const Spacer(),
                            if (hasAnyFilter)
                            GestureDetector(
                              onTap: () {
                                setState(_resetPagination);
                                sheetRef
                                    .read(readStatusFilterProvider.notifier)
                                    .setFilter(ReadStatusFilter.all);
                                sheetRef
                                    .read(
                                      selectedTopicCategoriesProvider.notifier,
                                    )
                                    .clear();
                                sheetRef
                                    .read(personalizedFilterProvider.notifier)
                                    .setEnabled(false);
                                sheetRef
                                    .read(selectedCourseFilterProvider.notifier)
                                    .clear();
                              },
                              child: const Text(
                                'Đặt lại',
                                style: TextStyle(
                                  fontFamily: WarmPearlTypography.displayFont,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: WarmPearlColors.appleBlue,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 1. Read Status + Mark All Read
                      Row(
                        children: [
                          const Text(
                            'Trạng thái đọc',
                            style: TextStyle(
                              fontFamily: WarmPearlTypography.displayFont,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: WarmPearlColors.inkSecondary,
                            ),
                          ),
                          const Spacer(),
                          if (unreadCount > 0)
                            GestureDetector(
                              onTap: _isMarkingAllRead
                                  ? null
                                  : () async {
                                      await _handleMarkAllRead();
                                      if (sheetCtx.mounted) {
                                        Navigator.of(sheetCtx).pop();
                                      }
                                    },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  Icon(
                                    Icons.done_all_rounded,
                                    size: 15,
                                    color: WarmPearlColors.appleBlue,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Đánh dấu đọc hết',
                                    style: TextStyle(
                                      fontFamily:
                                          WarmPearlTypography.displayFont,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: WarmPearlColors.appleBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildSheetStatusPill(
                            label: 'Tất cả',
                            value: ReadStatusFilter.all,
                            current: readStatusFilter,
                            sheetRef: sheetRef,
                          ),
                          _buildSheetStatusPill(
                            label: unreadCount > 0
                                ? 'Chưa đọc ($unreadCount)'
                                : 'Chưa đọc',
                            value: ReadStatusFilter.unread,
                            current: readStatusFilter,
                            sheetRef: sheetRef,
                          ),
                          _buildSheetStatusPill(
                            label: 'Đã đọc',
                            value: ReadStatusFilter.read,
                            current: readStatusFilter,
                            sheetRef: sheetRef,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // 2. Topic Filters (with Personalized Option)
                      const Text(
                        'Loại tin',
                        style: TextStyle(
                          fontFamily: WarmPearlTypography.displayFont,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: WarmPearlColors.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          // Cá nhân hóa option (filters strictly by student's configured topics)
                          GestureDetector(
                            onTap: () {
                              setState(_resetPagination);
                              final next = !isPersonalizedFilter;
                              if (next) {
                                sheetRef
                                    .read(
                                      selectedTopicCategoriesProvider.notifier,
                                    )
                                    .clear();
                              }
                              sheetRef
                                  .read(personalizedFilterProvider.notifier)
                                  .setEnabled(next);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isPersonalizedFilter
                                    ? WarmPearlColors.coralSoft
                                    : WarmPearlColors.contentCardBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: isPersonalizedFilter
                                      ? WarmPearlColors.coralBorder
                                      : WarmPearlColors.outerHairline,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '✨ Cá nhân hóa',
                                    style: TextStyle(
                                      fontFamily: WarmPearlTypography.bodyFont,
                                      fontSize: 12,
                                      fontWeight: isPersonalizedFilter
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: isPersonalizedFilter
                                          ? WarmPearlColors.coralInk
                                          : WarmPearlColors.inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          ..._topicFilters.map((t) {
                            final isSelected = !isPersonalizedFilter &&
                                selectedTopics.contains(t['code']);
                            return GestureDetector(
                              onTap: () {
                                setState(_resetPagination);
                                if (isPersonalizedFilter) {
                                  sheetRef
                                      .read(personalizedFilterProvider.notifier)
                                      .setEnabled(false);
                                }
                                sheetRef
                                    .read(
                                      selectedTopicCategoriesProvider.notifier,
                                    )
                                    .toggle(t['code']!);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? WarmPearlColors.appleBlueSoft
                                      : WarmPearlColors.contentCardBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isSelected
                                        ? WarmPearlColors.appleBlueBorder
                                        : WarmPearlColors.outerHairline,
                                  ),
                                ),
                                child: Text(
                                  t['label']!,
                                  style: TextStyle(
                                    fontFamily: WarmPearlTypography.bodyFont,
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? WarmPearlColors.appleBlue
                                        : WarmPearlColors.inkPrimary,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                      if (isPersonalizedFilter) ...[
                        const SizedBox(height: 8),
                        Text(
                          userTopics.isEmpty
                              ? 'Bạn chưa chọn chủ đề nào trong mục Cài đặt → Chủ đề quan tâm.'
                              : 'Đang lọc theo ${userTopics.length} chủ đề đã thiết lập trong Cài đặt.',
                          style: const TextStyle(
                            fontFamily: WarmPearlTypography.bodyFont,
                            fontSize: 11.5,
                            color: WarmPearlColors.coralInk,
                          ),
                        ),
                      ],

                      if (courseFilter != null) ...[
                        const SizedBox(height: 18),
                        const Text(
                          'Học phần đang chọn',
                          style: TextStyle(
                            fontFamily: WarmPearlTypography.displayFont,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: WarmPearlColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () {
                            sheetRef
                                .read(selectedCourseFilterProvider.notifier)
                                .clear();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: WarmPearlColors.violetSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: WarmPearlColors.violetBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${courseFilter.courseCode} • Bấm để bỏ lọc',
                                  style: const TextStyle(
                                    fontFamily: WarmPearlTypography.displayFont,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: WarmPearlColors.violet,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: WarmPearlColors.violet,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
          ),
        );
      },
    );
  }

  Widget _buildSheetStatusPill({
    required String label,
    required ReadStatusFilter value,
    required ReadStatusFilter current,
    required WidgetRef sheetRef,
  }) {
    final isSelected = value == current;
    return GestureDetector(
      onTap: () {
        if (value == current) return;
        setState(_resetPagination);
        sheetRef.read(readStatusFilterProvider.notifier).setFilter(value);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? WarmPearlColors.appleBlueSoft
              : WarmPearlColors.contentCardBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? WarmPearlColors.appleBlueBorder
                : WarmPearlColors.outerHairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: WarmPearlTypography.displayFont,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected
                ? WarmPearlColors.appleBlue
                : WarmPearlColors.inkPrimary,
          ),
        ),
      ),
    );
  }

  void _showCardActionsSheet(
    NotificationItem item,
    String realUrl,
    bool isFb,
    dynamic session,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(
                  sigmaX: WarmPearlBlurs.sheet,
                  sigmaY: WarmPearlBlurs.sheet,
                ),
                child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          decoration: const BoxDecoration(
            color: WarmPearlColors.sheetBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(
              top: BorderSide(color: WarmPearlColors.outerHairline),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: WarmPearlColors.sheetHandle,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.alarm_add_rounded,
                  color: WarmPearlColors.coralInk,
                ),
                title: const Text('Thêm nhắc nhở'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  showAddReminderModal(context, ref, item, session);
                },
              ),
              ListTile(
                leading: Icon(
                  item.isRead
                      ? Icons.mark_email_unread_outlined
                      : Icons.done_all_rounded,
                  color: WarmPearlColors.appleBlue,
                ),
                title: Text(
                  item.isRead ? 'Đánh dấu chưa đọc' : 'Đánh dấu đã đọc',
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _toggleReadQuick(item);
                },
              ),
              ListTile(
                leading: Icon(
                  isFb ? Icons.facebook_rounded : Icons.open_in_new_rounded,
                  color: isFb ? WarmPearlColors.fbBlue : WarmPearlColors.inkPrimary,
                ),
                title: Text(isFb ? 'Xem trên Facebook' : 'Mở bài viết gốc'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _openUrl(realUrl);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.copy_rounded,
                  color: WarmPearlColors.inkSecondary,
                ),
                title: const Text('Sao chép liên kết'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _copyUrl(realUrl);
                },
              ),
            ],
          ),
        ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFeedCard(NotificationItem item, dynamic session) {
    final isFb = item.sourceChannel == 'FB_CTSV' ||
        item.sourceChannel == 'FB_TUVAN_SV' ||
        (item.sourceUrl != null && item.sourceUrl!.contains('facebook.com'));

    final realUrl = item.sourceUrl?.trim().isNotEmpty == true
        ? item.sourceUrl!.trim()
        : (item.sourceChannel == 'FB_TUVAN_SV'
            ? 'https://www.facebook.com/tuvansinhvien.dut'
            : (item.sourceChannel == 'FB_CTSV'
                ? 'https://www.facebook.com/ctsvdhbkdhdn'
                : 'https://sv.dut.udn.vn'));

    final metaText = item.courseCode != null && item.courseCode!.isNotEmpty
        ? '${item.sourceTitle} • ${item.formattedPublishedAt} • ${item.courseCode}'
        : '${item.sourceTitle} • ${item.formattedPublishedAt}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Dismissible(
          key: ValueKey('feed_card_${item.id}'),
          dismissThresholds: const {
            DismissDirection.startToEnd: 0.25,
            DismissDirection.endToStart: 0.25,
          },
          confirmDismiss: (direction) async {
            if (direction == DismissDirection.startToEnd) {
              await _toggleReadQuick(item);
            } else if (direction == DismissDirection.endToStart) {
              showAddReminderModal(context, ref, item, session);
            }
            return false;
          },
          // Swipe Left -> Right: Quick Toggle Read
          background: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: item.isRead
                  ? WarmPearlColors.appleBlue
                  : WarmPearlColors.mint,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item.isRead
                      ? Icons.mark_email_unread_outlined
                      : Icons.done_all_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  item.isRead ? 'Chưa đọc' : 'Đã đọc',
                  style: const TextStyle(
                    fontFamily: WarmPearlTypography.displayFont,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          // Swipe Right -> Left: Quick Add Reminder
          secondaryBackground: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              gradient: WarmPearlGradients.coralButton,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Text(
                  'Nhắc nhở',
                  style: TextStyle(
                    fontFamily: WarmPearlTypography.displayFont,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 8),
                Icon(
                  Icons.alarm_add_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ],
            ),
          ),
          child: GestureDetector(
            onTap: () => context.push('/notifications/${item.id}'),
            onLongPress: () => _showCardActionsSheet(item, realUrl, isFb, session),
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: item.isRead
                    ? Colors.white.withValues(alpha: 0.78)
                    : WarmPearlColors.contentCardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: item.isRead
                      ? WarmPearlColors.outerHairline
                      : WarmPearlColors.outerHairlineStrong,
                  width: 1,
                ),
                boxShadow: WarmPearlShadows.glassSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Minimal Metadata Row (Neutral grey + subtle unread blue dot)
                  Row(
                    children: [
                      if (!item.isRead) ...[
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 7),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: item.isEmergency
                                ? WarmPearlColors.coralFrom
                                : WarmPearlColors.appleBlue,
                          ),
                        ),
                      ],
                      Expanded(
                        child: Text(
                          metaText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: WarmPearlTypography.bodyFont,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF6E6E73),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // 2. Title in Sentence case
                  Text(
                    _toSentenceCase(item.title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: WarmPearlTypography.displayFont,
                      fontSize: 15,
                      fontWeight:
                          item.isRead ? FontWeight.w600 : FontWeight.w700,
                      color: item.isRead
                          ? WarmPearlColors.inkSecondary
                          : WarmPearlColors.inkPrimary,
                      height: 1.32,
                    ),
                  ),

                  // 3. 2-Line Excerpt
                  if (item.summary.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      item.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: WarmPearlTypography.bodyFont,
                        fontSize: 12.5,
                        color: WarmPearlColors.inkSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
