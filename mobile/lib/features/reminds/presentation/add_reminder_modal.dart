import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/presentation/app_toast.dart';
import '../../../core/presentation/warm_pearl_tokens.dart';
import '../../deadlines/presentation/deadlines_screen.dart';
import '../../notifications/domain/notification_item.dart';
import 'quick_reminder_preferences_provider.dart';

String _toReminderSentenceCase(String raw) {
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

  if (upperCount <= lowerCount * 1.5 || upperCount < 4) {
    return trimmed;
  }

  var text = trimmed.toLowerCase();
  final firstLetterIdx = text.indexOf(RegExp(r'[a-zà-ỹ]'));
  if (firstLetterIdx != -1) {
    text = text.substring(0, firstLetterIdx) +
        text[firstLetterIdx].toUpperCase() +
        text.substring(firstLetterIdx + 1);
  }

  return text
      .replaceAllMapped(
        RegExp(
          r'\b(dut|ctsv|sv|đhbk|đhđn|cntt|toeic|ielts|vstep|bđcl|gdqp|gdđh|clb|ktx)\b',
        ),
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
}

/// Shows the HIG-compliant Warm Pearl Liquid Glass Add Reminder Bottom Sheet.
/// Strictly enforces notification_id link and zero mock tasks.
Future<void> showAddReminderModal(
  BuildContext context,
  WidgetRef ref,
  NotificationItem notif,
  dynamic session,
) async {
  final titleCtrl = TextEditingController(
    text: _toReminderSentenceCase(notif.title),
  );
  final descCtrl = TextEditingController(
    text: notif.summary.isNotEmpty ? notif.summary : notif.content,
  );
  final courseCtrl = TextEditingController(text: notif.courseCode ?? '');

  final prefs = ref.read(quickReminderPreferencesProvider);

  final now = DateTime.now();
  final hasValidDeadline =
      notif.deadlineAt != null && notif.deadlineAt!.toLocal().isAfter(now);
  final Set<String> selectedPresetIds =
      hasValidDeadline ? <String>{} : <String>{'1_day'};
  final List<DateTime> customDates =
      hasValidDeadline ? <DateTime>[notif.deadlineAt!.toLocal()] : <DateTime>[];
  String? timeErrorMsg;
  bool syncToGoogleCalendar = prefs.autoSyncGoogleCalendarByDefault;

  final availablePresets = kAvailableQuickPresets
      .where((p) => prefs.enabledOptionIds.contains(p.id))
      .toList();

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: StatefulBuilder(
          builder: (ctx, setDlgState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

            return ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(32)),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.88,
                  ),
                  padding: EdgeInsets.fromLTRB(18, 12, 18, 26 + bottomInset),
                  decoration: BoxDecoration(
                    color: const Color(0xDBFFFFFF), // 86% frosted white prevents text bleed-through
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(32)),
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.92),
                        width: 1.5,
                      ),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x24000000),
                        blurRadius: 40,
                        offset: Offset(0, -14),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Drag handle
                        Center(
                          child: Container(
                            width: 40,
                            height: 4.5,
                            decoration: BoxDecoration(
                              color: WarmPearlColors.sheetHandle,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Header with compact source metadata line (unified Apple Blue accent)
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEBF3FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: WarmPearlColors.appleBlueBorder,
                                ),
                              ),
                              child: const Icon(
                                Icons.alarm_add_rounded,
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
                                    'Thêm Nhắc Nhở Cá Nhân',
                                    style: TextStyle(
                                      fontFamily:
                                          WarmPearlTypography.displayFont,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: WarmPearlColors.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${notif.sourceTitle} • ${notif.formattedPublishedAt}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: WarmPearlTypography.bodyFont,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF6E6E73),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Single concise Title Input with Quick Clear (×) button
                        Container(
                          height: 46,
                          padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: WarmPearlColors.outerHairlineStrong,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: titleCtrl,
                                  onChanged: (_) => setDlgState(() {}),
                                  style: const TextStyle(
                                    fontFamily: WarmPearlTypography.bodyFont,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: WarmPearlColors.inkPrimary,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText: 'Tiêu đề nhắc việc...',
                                    hintStyle: TextStyle(
                                      color: WarmPearlColors.inkMuted,
                                      fontSize: 13,
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              if (titleCtrl.text.isNotEmpty)
                                GestureDetector(
                                  onTap: () {
                                    titleCtrl.clear();
                                    setDlgState(() {});
                                  },
                                  behavior: HitTestBehavior.opaque,
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.cancel_rounded,
                                      size: 18,
                                      color: WarmPearlColors.inkMuted,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Uniform 3-column Quick Presets Grid (3x2, 36px equal height pills)
                        if (availablePresets.isNotEmpty) ...[
                          Row(
                            children: [
                              const Icon(
                                Icons.bolt_rounded,
                                size: 15,
                                color: WarmPearlColors.appleBlue,
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'Chọn mốc nhắc nhanh:',
                                style: TextStyle(
                                  fontFamily: WarmPearlTypography.displayFont,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: WarmPearlColors.inkSecondary,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${selectedPresetIds.length + customDates.length} mốc',
                                style: const TextStyle(
                                  fontFamily: WarmPearlTypography.displayFont,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: WarmPearlColors.appleBlue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ..._buildPresetGridRows(
                            presets: availablePresets,
                            selectedIds: selectedPresetIds,
                            onToggle: (id) {
                              setDlgState(() {
                                timeErrorMsg = null;
                                if (selectedPresetIds.contains(id)) {
                                  selectedPresetIds.remove(id);
                                } else {
                                  selectedPresetIds.add(id);
                                }
                              });
                            },
                          ),
                          const SizedBox(height: 10),
                        ],

                        // Custom Date Time Chips (Unified Apple Blue accent)
                        if (customDates.isNotEmpty) ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: customDates.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final dt = entry.value;
                              return Container(
                                padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEBF3FF),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: WarmPearlColors.appleBlueBorder,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.schedule_rounded,
                                      size: 13,
                                      color: WarmPearlColors.appleBlue,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      DateFormat('dd/MM/yyyy HH:mm')
                                          .format(dt.toLocal()),
                                      style: const TextStyle(
                                        fontFamily:
                                            WarmPearlTypography.displayFont,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: WarmPearlColors.appleBlue,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    GestureDetector(
                                      onTap: () {
                                        setDlgState(() {
                                          customDates.removeAt(idx);
                                        });
                                      },
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 14,
                                        color: WarmPearlColors.appleBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Add Custom Date Time Picker Button
                        GestureDetector(
                          onTap: () async {
                            final nowLocal = DateTime.now();
                            final todayFloor = DateTime(
                              nowLocal.year,
                              nowLocal.month,
                              nowLocal.day,
                            );
                            final seedDate = customDates.isNotEmpty
                                ? customDates.last
                                : nowLocal.add(const Duration(hours: 2));
                            final pickedDate = await showDatePicker(
                              context: ctx,
                              initialDate: seedDate.isBefore(todayFloor)
                                  ? todayFloor
                                  : seedDate,
                              firstDate: todayFloor,
                              lastDate: nowLocal.add(const Duration(days: 365)),
                            );
                            if (pickedDate != null && ctx.mounted) {
                              final pickedTime = await showTimePicker(
                                context: ctx,
                                initialTime: TimeOfDay.fromDateTime(seedDate),
                              );
                              if (pickedTime != null) {
                                final candidate = DateTime(
                                  pickedDate.year,
                                  pickedDate.month,
                                  pickedDate.day,
                                  pickedTime.hour,
                                  pickedTime.minute,
                                );
                                setDlgState(() {
                                  if (!candidate.isAfter(DateTime.now())) {
                                    timeErrorMsg =
                                        'Thời gian nhắc nhở phải ở tương lai (sau thời điểm hiện tại).';
                                  } else {
                                    timeErrorMsg = null;
                                    final already = customDates.any((d) =>
                                        d.difference(candidate).inMinutes.abs() <
                                        1);
                                    if (!already) {
                                      customDates.add(candidate);
                                    }
                                  }
                                });
                              }
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: WarmPearlColors.outerHairline,
                              ),
                            ),
                            child: Row(
                              children: const [
                                Icon(
                                  Icons.add_alarm_rounded,
                                  size: 18,
                                  color: WarmPearlColors.appleBlue,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Thêm mốc thời gian tùy chỉnh',
                                    style: TextStyle(
                                      fontFamily:
                                          WarmPearlTypography.displayFont,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: WarmPearlColors.inkPrimary,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.edit_calendar_rounded,
                                  size: 16,
                                  color: WarmPearlColors.inkMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (timeErrorMsg != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            timeErrorMsg!,
                            style: const TextStyle(
                              fontFamily: WarmPearlTypography.bodyFont,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: WarmPearlColors.rose,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),

                        // Google Calendar Sync Switch (Unified Apple Blue accent)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: WarmPearlColors.outerHairline,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_month_rounded,
                                size: 18,
                                color: WarmPearlColors.appleBlue,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Đồng bộ lên Google Calendar',
                                  style: TextStyle(
                                    fontFamily: WarmPearlTypography.bodyFont,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: WarmPearlColors.inkPrimary,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: syncToGoogleCalendar,
                                onChanged: (val) {
                                  setDlgState(
                                    () => syncToGoogleCalendar = val,
                                  );
                                },
                                activeTrackColor: WarmPearlColors.appleBlue,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Liquid Glass Tinted Submit Pill (Apple Blue translucent specular capsule)
                        GestureDetector(
                          onTap: () async {
                            final title = titleCtrl.text.trim();
                            if (title.isEmpty) {
                              setDlgState(() {
                                timeErrorMsg = 'Vui lòng nhập tiêu đề nhắc việc.';
                              });
                              return;
                            }

                            final refNow = DateTime.now();
                            final targets = <DateTime>[];
                            for (final preset in availablePresets) {
                              if (selectedPresetIds.contains(preset.id)) {
                                targets.add(preset.calculateTargetDate(refNow));
                              }
                            }
                            for (final custom in customDates) {
                              if (custom.isAfter(refNow)) {
                                targets.add(custom);
                              }
                            }

                            if (targets.isEmpty) {
                              setDlgState(() {
                                timeErrorMsg =
                                    'Vui lòng chọn ít nhất 1 mốc nhắc nhở trong tương lai.';
                              });
                              return;
                            }

                            targets.sort((a, b) => a.compareTo(b));
                            Navigator.of(ctx).pop();

                            final studentId = session?.studentCode ?? '';

                            try {
                              bool anySynced = false;
                              for (var i = 0; i < targets.length; i++) {
                                final targetDt = targets[i];
                                final suffix = targets.length > 1
                                    ? ' (${DateFormat('dd/MM HH:mm').format(targetDt.toLocal())})'
                                    : '';
                                final res = await ref.read(dioProvider).post(
                                  '/api/v1/deadlines',
                                  data: {
                                    'student_id': studentId,
                                    'title': '$title$suffix',
                                    'course_code':
                                        courseCtrl.text.trim().isEmpty
                                            ? null
                                            : courseCtrl.text.trim(),
                                    'description': descCtrl.text.trim(),
                                    // Always send UTC ISO string with Z so Docker backend never shifts by 7h
                                    'due_date':
                                        targetDt.toUtc().toIso8601String(),
                                    'notification_id': notif.id.toString(),
                                    'item_type': 'REMINDER',
                                    'sync_google_calendar':
                                        syncToGoogleCalendar,
                                  },
                                );
                                if (res.data['data']
                                            ?['google_calendar_synced'] ==
                                        true ||
                                    res.data['google_calendar_synced'] ==
                                        true) {
                                  anySynced = true;
                                }
                              }

                              ref.invalidate(deadlinesListProvider);

                              if (context.mounted) {
                                final countText = targets.length > 1
                                    ? '${targets.length} mốc nhắc nhở'
                                    : 'nhắc nhở';

                                if (anySynced) {
                                  AppToast.showSuccess(
                                    context,
                                    '⏰ Đã thêm $countText và tự động đồng bộ Google Calendar',
                                    actionLabel: 'Xem ngay',
                                    onAction: () =>
                                        context.go('/deadlines?scope=personal'),
                                  );
                                } else if (syncToGoogleCalendar) {
                                  AppToast.showInfo(
                                    context,
                                    '⏰ Đã lưu $countText. (Lưu ý: Chưa liên kết Google Calendar trong Cài đặt)',
                                    actionLabel: 'Kết nối',
                                    onAction: () =>
                                        context.go('/profile?tab=settings'),
                                  );
                                } else {
                                  AppToast.showSuccess(
                                    context,
                                    '⏰ Đã thêm $countText: "$title"',
                                    actionLabel: 'Xem ngay',
                                    onAction: () =>
                                        context.go('/deadlines?scope=personal'),
                                  );
                                }
                              }
                            } catch (err) {
                              if (context.mounted) {
                                AppToast.showError(
                                  context,
                                  'Lỗi thêm nhắc nhở: $err',
                                );
                              }
                            }
                          },
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x38007AFF),
                                  blurRadius: 18,
                                  offset: Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: BackdropFilter(
                                filter: ui.ImageFilter.blur(
                                  sigmaX: 16,
                                  sigmaY: 16,
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0xEB0A84FF),
                                        Color(0xD9007AFF),
                                      ],
                                    ),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.55),
                                      width: 1,
                                    ),
                                  ),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned(
                                        top: 0,
                                        left: 24,
                                        right: 24,
                                        child: Container(
                                          height: 1.2,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.white
                                                    .withValues(alpha: 0),
                                                Colors.white
                                                    .withValues(alpha: 0.85),
                                                Colors.white
                                                    .withValues(alpha: 0),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const Text(
                                        'Lưu nhắc việc',
                                        style: TextStyle(
                                          fontFamily:
                                              WarmPearlTypography.displayFont,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
    ),
  );
}

List<Widget> _buildPresetGridRows({
  required List<QuickPresetOption> presets,
  required Set<String> selectedIds,
  required ValueChanged<String> onToggle,
}) {
  final rows = <Widget>[];
  for (var i = 0; i < presets.length; i += 3) {
    final slice = presets.sublist(i, (i + 3).clamp(0, presets.length));
    rows.add(
      Padding(
        padding: EdgeInsets.only(bottom: i + 3 < presets.length ? 8 : 0),
        child: Row(
          children: [
            for (var col = 0; col < 3; col++) ...[
              if (col > 0) const SizedBox(width: 8),
              if (col < slice.length)
                Expanded(
                  child: _buildPresetGridTile(
                    preset: slice[col],
                    isActive: selectedIds.contains(slice[col].id),
                    onTap: () => onToggle(slice[col].id),
                  ),
                )
              else
                const Expanded(child: SizedBox(height: 36)),
            ],
          ],
        ),
      ),
    );
  }
  return rows;
}

Widget _buildPresetGridTile({
  required QuickPresetOption preset,
  required bool isActive,
  required VoidCallback onTap,
}) {
  return GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: WarmPearlMotion.spring,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: isActive
            ? const Color(0xFFEBF3FF)
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isActive
              ? WarmPearlColors.appleBlueBorder
              : WarmPearlColors.outerHairline,
          width: 1,
        ),
        boxShadow: isActive ? null : WarmPearlShadows.glassSm,
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isActive) ...[
              const Icon(
                Icons.check_rounded,
                size: 13,
                color: WarmPearlColors.appleBlue,
              ),
              const SizedBox(width: 3),
            ],
            Text(
              preset.label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: WarmPearlTypography.bodyFont,
                fontSize: 11.5,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                color: isActive
                    ? WarmPearlColors.appleBlue
                    : WarmPearlColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
