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

class PersonalizedFilterNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnabled(bool enabled) {
    state = enabled;
  }

  void toggle() {
    state = !state;
  }
}

final personalizedFilterProvider =
    NotifierProvider<PersonalizedFilterNotifier, bool>(
  PersonalizedFilterNotifier.new,
);

List<String> normalizeTopicCodes(List<dynamic> raw) {
  final mapped = <String>{};
  for (final item in raw) {
    switch (item.toString().trim().toUpperCase()) {
      case 'HOC_VU':
        mapped.addAll(['ACADEMIC', 'GRADE', 'ADMINISTRATIVE']);
        break;
      case 'HOC_TAP':
      case 'ACADEMIC':
        mapped.add('ACADEMIC');
        break;
      case 'DIEM_SO':
      case 'GRADE':
        mapped.add('GRADE');
        break;
      case 'HANH_CHINH':
      case 'ADMINISTRATIVE':
        mapped.add('ADMINISTRATIVE');
        break;
      case 'HOAT_DONG_SV':
      case 'SU_KIEN':
      case 'EVENT':
        mapped.add('EVENT');
        break;
      case 'TUYEN_DUNG':
      case 'NGHE_NGHIEP':
      case 'CAREER':
        mapped.add('CAREER');
        break;
      case 'HOC_BONG':
      case 'SCHOLARSHIP':
        mapped.add('SCHOLARSHIP');
        break;
    }
  }
  return mapped.toList();
}

final studentInterestedTopicsProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
  final session = ref.watch(authControllerProvider).session;
  final studentCode = session?.studentCode ?? '';
  final fallback = normalizeTopicCodes(session?.interestedTopics ?? const []);
  if (studentCode.isEmpty) return fallback;

  try {
    final res = await ref.watch(dioProvider).get(
      '/api/v1/students/preferences',
      queryParameters: {'student_code': studentCode},
    );
    final data = res.data?['data'];
    if (data is Map && data['interested_topics'] is List) {
      return normalizeTopicCodes(data['interested_topics'] as List);
    }
  } catch (_) {}
  return fallback;
});

final followedFanpagesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final studentCode =
      ref.watch(authControllerProvider).session?.studentCode ?? '';
  if (studentCode.isEmpty) return const [];
  try {
    final res = await ref.watch(dioProvider).get(
      '/api/v1/facebook/followed',
      queryParameters: {'student_id': studentCode},
    );
    final data = res.data?['data'];
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
  } catch (_) {}
  return const [];
});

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
  final selectedTopics = ref.watch(selectedTopicCategoriesProvider);
  final isPersonalizedFilter = ref.watch(personalizedFilterProvider);
  final userTopics = ref.watch(studentInterestedTopicsProvider).asData?.value ??
      normalizeTopicCodes(authState.session?.interestedTopics ?? const []);
  final readStatus = ref.watch(readStatusFilterProvider);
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

  return ref.watch(notificationRepositoryProvider).fetchNotifications(
    studentId: studentId,
    sourceChannel: selectedSources.isEmpty ? null : selectedSources.join(','),
    categories: categoriesParam,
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
