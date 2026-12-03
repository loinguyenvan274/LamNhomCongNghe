import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/presentation/app_toast.dart';
import '../../../../core/presentation/warm_pearl_tokens.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../notifications/presentation/follow_fanpage_sheet.dart';
import '../../../notifications/presentation/notification_providers.dart';

class _DutDirectorySource {
  const _DutDirectorySource({
    required this.group,
    required this.name,
    required this.url,
    this.isGroup = false,
  });

  final String group;
  final String name;
  final String url;
  final bool isGroup;
}

class FollowedFanpagesCard extends ConsumerStatefulWidget {
  const FollowedFanpagesCard({super.key});

  @override
  ConsumerState<FollowedFanpagesCard> createState() =>
      _FollowedFanpagesCardState();
}

class _FollowedFanpagesCardState extends ConsumerState<FollowedFanpagesCard> {
  static const List<_DutDirectorySource> _defaultDirectory = [
    // Cấp trường
    _DutDirectorySource(
      group: 'Cấp trường',
      name: 'Fanpage Trường',
      url: 'https://www.facebook.com/bachkhoaDUT',
    ),
    _DutDirectorySource(
      group: 'Cấp trường',
      name: 'Fanpage Tuyển sinh',
      url: 'https://www.facebook.com/DUTpage',
    ),
    _DutDirectorySource(
      group: 'Cấp trường',
      name: 'Group Tuyển sinh',
      url: 'https://www.facebook.com/groups/tuyensinhbkdn',
      isGroup: true,
    ),
    _DutDirectorySource(
      group: 'Cấp trường',
      name: 'Phòng Công tác sinh viên',
      url: 'https://www.facebook.com/ctsvdhbkdhdn',
    ),
    _DutDirectorySource(
      group: 'Cấp trường',
      name: 'Đoàn Thanh niên Trường',
      url: 'https://www.facebook.com/DoanThanhnienTruongDHBKDN',
    ),
    _DutDirectorySource(
      group: 'Cấp trường',
      name: 'Hội Sinh viên Trường',
      url: 'https://www.facebook.com/Hoisinhvientruongdaihocbachkhoa',
    ),
    _DutDirectorySource(
      group: 'Cấp trường',
      name: 'Group cộng đồng sinh viên DUT',
      url: 'https://www.facebook.com/groups/daihocbachkhoadanang2021',
      isGroup: true,
    ),

    // Khoa và liên chi đoàn
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa Công nghệ Thông tin',
      url: 'https://www.facebook.com/dut.itf',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'LCĐ Khoa CNTT',
      url: 'https://www.facebook.com/profile.php?id=61555252208653',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa Điện',
      url: 'https://www.facebook.com/khoadienDUT',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa Điện tử – Viễn thông',
      url: 'https://www.facebook.com/khoadtvt.bkdn',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa Cơ khí',
      url: 'https://www.facebook.com/cokhi.dut.udn.vn',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa Cơ khí Giao thông',
      url: 'https://www.facebook.com/khoacokhigiaothong',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa KHCN Tiên tiến (FAST)',
      url: 'https://www.facebook.com/fast.dhbk.dhdn',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa Quản lý Dự án',
      url: 'https://www.facebook.com/fpm.udn.vn',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa Xây dựng Dân dụng & Công nghiệp',
      url: 'https://www.facebook.com/xaydungbkdn',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'LCĐ Khoa Xây dựng Dân dụng',
      url: 'https://www.facebook.com/lcdkhoaxaydungdandung',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'Khoa Môi trường',
      url: 'https://www.facebook.com/profile.php?id=100071930620455',
    ),
    _DutDirectorySource(
      group: 'Khoa và liên chi đoàn',
      name: 'LCĐ Khoa Môi trường',
      url: 'https://www.facebook.com/lcdkhoamoitruongdhbkdn',
    ),

    // Câu lạc bộ
    _DutDirectorySource(
      group: 'Câu lạc bộ',
      name: 'DUT AI Club',
      url: 'https://www.facebook.com/dut.aiclub',
    ),
    _DutDirectorySource(
      group: 'Câu lạc bộ',
      name: 'DUT Esports',
      url: 'https://www.facebook.com/svDUTEsports',
    ),
    _DutDirectorySource(
      group: 'Câu lạc bộ',
      name: 'CLB Công nghệ Thực phẩm',
      url: 'https://www.facebook.com/clb.cntp.dut',
    ),
  ];

  List<_DutDirectorySource> _directory = _defaultDirectory;
  List<Map<String, dynamic>> _allFollowed = [];
  bool _isLoading = true;
  final Set<String> _togglingUrls = <String>{};
  final Map<String, bool> _expandedGroups = {
    'Cấp trường': true,
    'Khoa và liên chi đoàn': false,
    'Câu lạc bộ': false,
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  String get _studentCode =>
      ref.read(authControllerProvider).session?.studentCode ?? '';

  String _normalizeUrl(String url) =>
      url.trim().toLowerCase().replaceAll(RegExp(r'/+$'), '');

  Future<void> _loadData() async {
    await Future.wait([
      _fetchDirectory(),
      _fetchPages(),
    ]);
  }

  Future<void> _fetchDirectory() async {
    try {
      final res = await ref.read(dioProvider).get('/api/v1/facebook/directory');
      final list = res.data?['data'];
      if (mounted && list is List && list.isNotEmpty) {
        final parsed = list.whereType<Map>().map((item) {
          return _DutDirectorySource(
            group: item['group']?.toString() ?? 'Cấp trường',
            name: item['name']?.toString() ?? 'Fanpage',
            url: item['clean_url']?.toString() ?? item['url']?.toString() ?? '',
            isGroup: item['is_group'] == true,
          );
        }).where((e) => e.url.isNotEmpty).toList();
        if (parsed.isNotEmpty) {
          setState(() => _directory = parsed);
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchPages() async {
    if (_studentCode.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    try {
      final dio = ref.read(dioProvider);
      final res = await dio.get(
        '/api/v1/facebook/followed',
        queryParameters: {'student_id': _studentCode},
      );
      if (mounted) {
        final list = res.data['data'] as List<dynamic>? ?? [];
        setState(() {
          _allFollowed = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Map<String, dynamic>? _findFollowedRecord(String url) {
    final norm = _normalizeUrl(url);
    for (final page in _allFollowed) {
      final pUrl = _normalizeUrl((page['page_url'] ?? '').toString());
      if (pUrl == norm) {
        return page;
      }
    }
    return null;
  }

  Future<void> _toggleDirectorySource(
    _DutDirectorySource source,
    bool enable,
  ) async {
    if (_studentCode.isEmpty) return;
    final normUrl = _normalizeUrl(source.url);
    if (_togglingUrls.contains(normUrl)) return;

    setState(() => _togglingUrls.add(normUrl));
    try {
      final dio = ref.read(dioProvider);
      if (enable) {
        await dio.post(
          '/api/v1/facebook/follow',
          data: {
            'student_id': _studentCode,
            'page_url': source.url,
            'page_name': source.name,
          },
        );
        if (mounted) {
          AppToast.showSuccess(context, 'Đã bật theo dõi ${source.name}');
        }
      } else {
        final record = _findFollowedRecord(source.url);
        if (record != null) {
          final id = record['id']?.toString() ?? '';
          if (id.isNotEmpty) {
            await dio.delete(
              '/api/v1/facebook/unfollow/$id',
              queryParameters: {'student_id': _studentCode},
              data: {'student_id': _studentCode},
            );
          }
        }
        if (mounted) {
          AppToast.showSuccess(context, 'Đã tắt theo dõi ${source.name}');
        }
      }
      await _fetchPages();
      ref.invalidate(followedFanpagesProvider);
      ref.invalidate(notificationFeedProvider);
    } catch (_) {
      if (mounted) {
        AppToast.showError(
          context,
          'Không thể cập nhật trạng thái theo dõi ${source.name}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _togglingUrls.remove(normUrl));
      }
    }
  }

  Future<void> _unfollow(String id, String name) async {
    try {
      final dio = ref.read(dioProvider);
      await dio.delete(
        '/api/v1/facebook/unfollow/$id',
        queryParameters: {'student_id': _studentCode},
        data: {'student_id': _studentCode},
      );
      if (mounted) {
        AppToast.showSuccess(context, 'Đã hủy theo dõi $name');
        await _fetchPages();
        ref.invalidate(followedFanpagesProvider);
        ref.invalidate(notificationFeedProvider);
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Lỗi hủy theo dõi Fanpage');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final directoryUrls = _directory.map((d) => _normalizeUrl(d.url)).toSet();
    final customExtraPages = _allFollowed.where((p) {
      final url = _normalizeUrl((p['page_url'] ?? '').toString());
      return url.isNotEmpty &&
          !directoryUrls.contains(url) &&
          !url.contains('tuvansinhvien.dut');
    }).toList();

    final groupNames = ['Cấp trường', 'Khoa và liên chi đoàn', 'Câu lạc bộ'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: WarmPearlColors.glassBgStrong,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: WarmPearlColors.glassBorderStrong,
          width: 1,
        ),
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
                  color: WarmPearlColors.fbSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.facebook_rounded,
                  color: WarmPearlColors.fbBlue,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Nguồn trường & Fanpage theo dõi',
                      style: TextStyle(
                        fontFamily: WarmPearlTypography.displayFont,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: WarmPearlColors.inkPrimary,
                      ),
                    ),
                    Text(
                      'Bật tắt theo dõi các trang chính thức của ĐHBK',
                      style: TextStyle(
                        fontFamily: WarmPearlTypography.bodyFont,
                        fontSize: 11.5,
                        color: WarmPearlColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Built-in Tư vấn SV fallback
          _buildFanpageItem(
            name: 'Tổ Tư vấn - Hỗ trợ Sinh viên',
            url: 'https://www.facebook.com/tuvansinhvien.dut',
            isDefault: true,
          ),

          const SizedBox(height: 10),

          if (_isLoading) ...[
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ] else ...[
            // 3 Grouped DUT Directory Lists with Switches
            ...groupNames.map((groupTitle) {
              final items = _directory
                  .where((item) => item.group == groupTitle)
                  .toList();
              if (items.isEmpty) return const SizedBox.shrink();

              final activeCount = items
                  .where((item) => _findFollowedRecord(item.url) != null)
                  .length;
              final isExpanded = _expandedGroups[groupTitle] ?? false;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: WarmPearlColors.outerHairline),
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _expandedGroups[groupTitle] = !isExpanded;
                        });
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                groupTitle,
                                style: const TextStyle(
                                  fontFamily: WarmPearlTypography.displayFont,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: WarmPearlColors.inkPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: activeCount > 0
                                    ? WarmPearlColors.appleBlueSoft
                                    : WarmPearlColors.trackBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$activeCount/${items.length} đang bật',
                                style: TextStyle(
                                  fontFamily: WarmPearlTypography.displayFont,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: activeCount > 0
                                      ? WarmPearlColors.appleBlue
                                      : WarmPearlColors.inkMuted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: WarmPearlColors.inkSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isExpanded) ...[
                      const Divider(
                        height: 1,
                        color: WarmPearlColors.glassDivider,
                      ),
                      ...items.map((source) {
                        final isFollowed =
                            _findFollowedRecord(source.url) != null;
                        final isBusy =
                            _togglingUrls.contains(_normalizeUrl(source.url));
                        return _buildDirectoryToggleRow(
                          source: source,
                          isFollowed: isFollowed,
                          isBusy: isBusy,
                        );
                      }),
                    ],
                  ],
                ),
              );
            }),

            // Custom manual extra pages (if user added links outside DUT directory)
            if (customExtraPages.isNotEmpty) ...[
              const SizedBox(height: 6),
              const Text(
                'Trang tùy chỉnh đã thêm',
                style: TextStyle(
                  fontFamily: WarmPearlTypography.displayFont,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: WarmPearlColors.inkSecondary,
                ),
              ),
              ...customExtraPages.map((page) {
                final id = page['id']?.toString() ?? '';
                final name = page['page_name']?.toString() ??
                    page['page_url']?.toString() ??
                    'Fanpage';
                final url = page['page_url']?.toString() ?? '';

                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: _buildFanpageItem(
                    name: name,
                    url: url,
                    isDefault: false,
                    onDelete: () => _unfollow(id, name),
                  ),
                );
              }),
            ],
          ],

          const SizedBox(height: 10),

          // Add Custom Fanpage Button
          GestureDetector(
            onTap: () async {
              await showFollowFanpageSheet(context);
              await _fetchPages();
              ref.invalidate(followedFanpagesProvider);
              ref.invalidate(notificationFeedProvider);
            },
            child: Container(
              height: 38,
              decoration: BoxDecoration(
                color: WarmPearlColors.fbPillBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: WarmPearlColors.fbPillBorder),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: WarmPearlColors.fbBlue,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Thêm link Fanpage khác',
                    style: TextStyle(
                      fontFamily: WarmPearlTypography.displayFont,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: WarmPearlColors.fbBlue,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectoryToggleRow({
    required _DutDirectorySource source,
    required bool isFollowed,
    required bool isBusy,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        children: [
          Icon(
            source.isGroup ? Icons.groups_rounded : Icons.facebook_rounded,
            size: 18,
            color: isFollowed ? WarmPearlColors.fbBlue : WarmPearlColors.inkMuted,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  source.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: WarmPearlTypography.displayFont,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: WarmPearlColors.inkPrimary,
                  ),
                ),
                Text(
                  source.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: WarmPearlTypography.bodyFont,
                    fontSize: 10,
                    color: WarmPearlColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isBusy)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: WarmPearlColors.appleBlue,
              ),
            )
          else
            Switch.adaptive(
              value: isFollowed,
              activeTrackColor: WarmPearlColors.appleBlue,
              onChanged: (val) => _toggleDirectorySource(source, val),
            ),
        ],
      ),
    );
  }

  Widget _buildFanpageItem({
    required String name,
    required String url,
    required bool isDefault,
    VoidCallback? onDelete,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WarmPearlColors.glassBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.facebook_rounded,
            size: 18,
            color: WarmPearlColors.fbBlue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: WarmPearlTypography.displayFont,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: WarmPearlColors.inkPrimary,
                  ),
                ),
                Text(
                  url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: WarmPearlTypography.bodyFont,
                    fontSize: 10,
                    color: WarmPearlColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (isDefault)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: WarmPearlColors.mintSoft,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Mặc định',
                style: TextStyle(
                  fontFamily: WarmPearlTypography.displayFont,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: WarmPearlColors.mint,
                ),
              ),
            )
          else if (onDelete != null)
            IconButton(
              icon: const Icon(
                Icons.close_rounded,
                size: 16,
                color: WarmPearlColors.rose,
              ),
              onPressed: onDelete,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }
}
