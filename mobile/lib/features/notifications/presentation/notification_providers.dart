import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/notification_api_service.dart';
import '../data/notification_repository_impl.dart';
import '../domain/notification_item.dart';
import '../domain/notification_repository.dart';

final notificationApiServiceProvider = Provider<NotificationApiService>((ref) {
  return NotificationApiService(ref.watch(dioProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepositoryImpl(ref.watch(notificationApiServiceProvider));
});

class SelectedSourcesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void toggle(String sourceCode) {
    if (sourceCode == 'ALL') {
      state = <String>{};
      return;
    }
    final next = Set<String>.from(state);
    if (next.contains(sourceCode)) {
      next.remove(sourceCode);
    } else {
      next.add(sourceCode);
    }
    state = next;
  }

  void clear() {
    state = <String>{};
  }
}

final selectedSourcesProvider =
    NotifierProvider<SelectedSourcesNotifier, Set<String>>(
  SelectedSourcesNotifier.new,
);

class SelectedTopicCategoriesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void toggle(String categoryCode) {
    final next = Set<String>.from(state);
    if (next.contains(categoryCode)) {
      next.remove(categoryCode);
    } else {
      next.add(categoryCode);
    }
    state = next;
  }

  void clear() {
    state = <String>{};
  }
}

final selectedTopicCategoriesProvider =
    NotifierProvider<SelectedTopicCategoriesNotifier, Set<String>>(
  SelectedTopicCategoriesNotifier.new,
);

class CourseFilter {
  final String courseCode;
  final String courseName;

  const CourseFilter({required this.courseCode, required this.courseName});
}

class SelectedCourseFilterNotifier extends Notifier<CourseFilter?> {
  @override
  CourseFilter? build() => null;

  void setFilter({required String courseCode, required String courseName}) {
    state = CourseFilter(courseCode: courseCode, courseName: courseName);
  }

  void clear() {
    state = null;
  }
}

final selectedCourseFilterProvider =
    NotifierProvider<SelectedCourseFilterNotifier, CourseFilter?>(
  SelectedCourseFilterNotifier.new,
);

class FeedSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) {
    state = query;
  }

  void clear() {
    state = '';
  }
}

final feedSearchQueryProvider =
    NotifierProvider<FeedSearchQueryNotifier, String>(
  FeedSearchQueryNotifier.new,
);

enum ReadStatusFilter {
  all,
  unread,
  read,
}

class ReadStatusFilterNotifier extends Notifier<ReadStatusFilter> {
  @override
  ReadStatusFilter build() => ReadStatusFilter.all;

  void setFilter(ReadStatusFilter filter) {
    state = filter;
  }
}

final readStatusFilterProvider =
    NotifierProvider<ReadStatusFilterNotifier, ReadStatusFilter>(
  ReadStatusFilterNotifier.new,
);

final notificationFeedProvider = FutureProvider.autoDispose<NotificationPage>((
  ref,
) {
  final authState = ref.watch(authControllerProvider);
  final studentId = authState.session?.studentCode ?? '';
  final selectedSources = ref.watch(selectedSourcesProvider);
  final readStatus = ref.watch(readStatusFilterProvider);
  final readStatusParam = switch (readStatus) {
    ReadStatusFilter.all => 'ALL',
    ReadStatusFilter.unread => 'UNREAD',
    ReadStatusFilter.read => 'READ',
  };
  return ref.watch(notificationRepositoryProvider).fetchNotifications(
    studentId: studentId,
    sourceChannel: selectedSources.isEmpty ? null : selectedSources.join(','),
    readStatus: readStatusParam,
    page: 1,
    limit: 20,
  );
});

final notificationsProvider =
    Provider.autoDispose<AsyncValue<List<NotificationItem>>>((ref) {
  final feedAsync = ref.watch(notificationFeedProvider);
  return feedAsync.whenData((page) => page.items);
});

final unreadNotificationsCountProvider = Provider.autoDispose<int>((ref) {
  final page = ref.watch(notificationFeedProvider).asData?.value;
  if (page == null) return 0;
  return page.unreadTotal > 0
      ? page.unreadTotal
      : page.items.where((n) => !n.isRead).length;
});

final urgentNotificationProvider =
    Provider.autoDispose<NotificationItem?>((ref) {
  final notifs = ref.watch(notificationsProvider).asData?.value ?? [];
  try {
    return notifs.firstWhere((n) => n.isEmergency && !n.isRead);
  } catch (_) {
    return null;
  }
});

final notificationDetailProvider = FutureProvider.autoDispose
    .family<NotificationItem, dynamic>((ref, id) {
      final authState = ref.watch(authControllerProvider);
      final studentId = authState.session?.studentCode ?? '';
      return ref.watch(notificationRepositoryProvider).fetchNotification(
        id,
        studentId: studentId,
      );
    });
