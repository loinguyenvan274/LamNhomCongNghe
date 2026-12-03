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

/// Shows the Warm Pearl Liquid Glass Add Reminder Bottom Sheet.
/// Strictly enforces notification_id link and zero mock tasks.
Future<void> showAddReminderModal(
  BuildContext context,
  WidgetRef ref,
  NotificationItem notif,
  dynamic session,
) async {
  final titleCtrl = TextEditingController(text: '[Nhắc nhở] ${notif.title}');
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

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.88,
          ),
          padding: EdgeInsets.fromLTRB(18, 12, 18, 26 + bottomInset),
          decoration: const BoxDecoration(
            color: WarmPearlColors.sheetBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(
              top: BorderSide(color: WarmPearlColors.white, width: 1.5),
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x29182036),
                blurRadius: 48,
                offset: Offset(0, -18),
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

                // Header
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: WarmPearlColors.coralSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: WarmPearlColors.coralBorder),
                      ),
                      child: const Icon(
                        Icons.alarm_add_rounded,
                        color: WarmPearlColors.coralInk,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Thêm Nhắc Nhở Cá Nhân',
                            style: TextStyle(
                              fontFamily: WarmPearlTypography.displayFont,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: WarmPearlColors.inkPrimary,
                            ),
                          ),
                          Text(
                            'Gắn liền với thông báo thực tế từ nhà trường',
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
                const SizedBox(height: 14),

                // Linked post preview card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: WarmPearlColors.glassBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: WarmPearlColors.coralSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          notif.sourceTitle,
                          style: const TextStyle(
                            fontFamily: WarmPearlTypography.displayFont,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: WarmPearlColors.coralInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          notif.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: WarmPearlTypography.displayFont,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: WarmPearlColors.inkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Title input
                Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: WarmPearlColors.inputBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: WarmPearlColors.inputBorder,
                      width: 1,
                    ),
                  ),
                  child: TextField(
                    controller: titleCtrl,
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
                const SizedBox(height: 10),

                // Multi-select Quick presets
                if (availablePresets.isNotEmpty) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        size: 15,
                        color: WarmPearlColors.coralInk,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Chọn một hoặc nhiều mốc nhắc:',
                        style: TextStyle(
                          fontFamily: WarmPearlTypography.displayFont,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: WarmPearlColors.inkSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${selectedPresetIds.length + customDates.length} mốc',
                        style: const TextStyle(
                          fontFamily: WarmPearlTypography.displayFont,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: WarmPearlColors.appleBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: availablePresets.map((preset) {
                      final isActive = selectedPresetIds.contains(preset.id);
                      return GestureDetector(
                        onTap: () {
                          setDlgState(() {
                            timeErrorMsg = null;
                            if (isActive) {
                              selectedPresetIds.remove(preset.id);
                            } else {
                              selectedPresetIds.add(preset.id);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isActive
                                ? WarmPearlColors.appleBlueSoft
                                : WarmPearlColors.contentCardBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isActive
                                  ? WarmPearlColors.appleBlueBorder
                                  : WarmPearlColors.outerHairline,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isActive) ...[
                                const Icon(
                                  Icons.check_rounded,
                                  size: 13,
                                  color: WarmPearlColors.appleBlue,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                preset.label,
                                style: TextStyle(
                                  fontFamily: WarmPearlTypography.bodyFont,
                                  fontSize: 11.5,
                                  fontWeight:
                                      isActive ? FontWeight.w700 : FontWeight.w600,
                                  color: isActive
                                      ? WarmPearlColors.appleBlue
                                      : WarmPearlColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                ],

                // Custom Date Time Chips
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
                          color: WarmPearlColors.coralSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: WarmPearlColors.coralBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 13,
                              color: WarmPearlColors.coralInk,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              DateFormat('dd/MM/yyyy HH:mm').format(dt.toLocal()),
                              style: const TextStyle(
                                fontFamily: WarmPearlTypography.displayFont,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: WarmPearlColors.coralInk,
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
                                color: WarmPearlColors.coralInk,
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
                    final todayFloor =
                        DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
                    final seedDate = customDates.isNotEmpty
                        ? customDates.last
                        : nowLocal.add(const Duration(hours: 2));
                    final pickedDate = await showDatePicker(
                      context: ctx,
                      initialDate:
                          seedDate.isBefore(todayFloor) ? todayFloor : seedDate,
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
                                d.difference(candidate).inMinutes.abs() < 1);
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
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: WarmPearlColors.contentCardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: WarmPearlColors.outerHairline),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_alarm_rounded,
                          size: 18,
                          color: WarmPearlColors.appleBlue,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Thêm mốc thời gian tùy chỉnh',
                            style: TextStyle(
                              fontFamily: WarmPearlTypography.displayFont,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: WarmPearlColors.inkPrimary,
                            ),
                          ),
                        ),
                        const Icon(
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

                // Google Calendar Sync Switch
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: WarmPearlColors.glassBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_month_rounded,
                        size: 18,
                        color: Color(0xFF1A73E8),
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
                          setDlgState(() => syncToGoogleCalendar = val);
                        },
                        activeTrackColor: WarmPearlColors.mint,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Submit Button
                GestureDetector(
                  onTap: () async {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) return;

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
                            'course_code': courseCtrl.text.trim().isEmpty
                                ? null
                                : courseCtrl.text.trim(),
                            'description': descCtrl.text.trim(),
                            // Always send UTC ISO string with Z so Docker backend never shifts by 7h
                            'due_date': targetDt.toUtc().toIso8601String(),
                            'notification_id': notif.id.toString(),
                            'item_type': 'REMINDER',
                            'sync_google_calendar': syncToGoogleCalendar,
                          },
                        );
                        if (res.data['data']?['google_calendar_synced'] == true ||
                            res.data['google_calendar_synced'] == true) {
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
                            onAction: () => context.go('/profile'),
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
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: WarmPearlGradients.coralButton,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [
                        BoxShadow(
                          color: WarmPearlColors.coralGlow,
                          blurRadius: 16,
                          offset: Offset(0, 5),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'Lưu nhắc việc',
                      style: TextStyle(
                        fontFamily: WarmPearlTypography.displayFont,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  ),
),
);
}
