import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../data/sources/notification_remote_source.dart';
import '../../domain/models/notification_counts.dart';
import '../../domain/models/notification_item.dart';
import '../../domain/repositories/notification_repository.dart';

/// Available tabs for filtering notifications.
enum NotificationTab { unread, read }

final notificationRemoteSourceProvider = Provider<NotificationRemoteSource>(
  (ref) => NotificationRemoteSource(ref.read(dioClientProvider)),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) =>
      NotificationRepositoryImpl(ref.read(notificationRemoteSourceProvider)),
);

final notificationCountProvider =
    FutureProvider.autoDispose<NotificationCounts>((ref) async {
      final repo = ref.read(notificationRepositoryProvider);
      return repo.getNotificationCounts();
    });

@immutable
class NotificationListState {
  const NotificationListState({
    this.isLoading = false,
    this.isMarkingAllAsRead = false,
    this.notifications = const [],
    this.selectedTab = NotificationTab.unread,
    this.searchQuery = '',
    this.selectedCategory = 'All',
    this.errorMessage,
    this.page = 1,
    this.hasMore = false,
    this.isLoadingMore = false,
  });

  final bool isLoading;
  final bool isMarkingAllAsRead;
  final List<NotificationItem> notifications;
  final NotificationTab selectedTab;
  final String searchQuery;
  final String selectedCategory;
  final String? errorMessage;
  final int page;
  final bool hasMore;
  final bool isLoadingMore;

  /// Returns list since backend is handling filtering,
  /// but we filter locally for unread tab to instantly remove marked-as-read items.
  List<NotificationItem> get filteredNotifications {
    return notifications.where((n) {
      if (selectedTab == NotificationTab.unread && n.isRead) return false;
      if (selectedTab == NotificationTab.read && !n.isRead) return false;
      if (selectedCategory != 'All' &&
          selectedCategory != 'Unread' &&
          (n.category ?? '').toLowerCase() != selectedCategory.toLowerCase())
        return false;
      if (selectedCategory == 'Unread' && n.isRead) return false;
      final query = searchQuery.trim().toLowerCase();
      return query.isEmpty ||
          n.title.toLowerCase().contains(query) ||
          n.message.toLowerCase().contains(query) ||
          (n.senderName ?? '').toLowerCase().contains(query);
    }).toList();
  }

  int get unreadCount => notifications.where((n) => !n.isRead).length;

  NotificationListState copyWith({
    bool? isLoading,
    bool? isMarkingAllAsRead,
    List<NotificationItem>? notifications,
    NotificationTab? selectedTab,
    String? searchQuery,
    String? selectedCategory,
    String? errorMessage,
    int? page,
    bool? hasMore,
    bool? isLoadingMore,
  }) {
    return NotificationListState(
      isLoading: isLoading ?? this.isLoading,
      isMarkingAllAsRead: isMarkingAllAsRead ?? this.isMarkingAllAsRead,
      notifications: notifications ?? this.notifications,
      selectedTab: selectedTab ?? this.selectedTab,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      errorMessage: errorMessage,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class NotificationListNotifier extends Notifier<NotificationListState> {
  @override
  NotificationListState build() {
    ref.onDispose(() => _searchDebouncer?.cancel());
    // Initial fetch
    Future.microtask(fetchNotifications);
    return const NotificationListState(isLoading: true);
  }

  Future<void> fetchNotifications() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = ref.read(notificationRepositoryProvider);

      final status = state.selectedTab == NotificationTab.unread
          ? 'unread'
          : 'read';
      final category =
          state.selectedCategory == 'All' || state.selectedCategory == 'Unread'
          ? null
          : state.selectedCategory.toLowerCase();
      String? search = state.searchQuery.isNotEmpty ? state.searchQuery : null;
      final result = await repo.getNotifications(
        page: 1,
        limit: 20,
        status: status,
        search: search,
        category: category,
      );
      state = state.copyWith(
        isLoading: false,
        notifications: result.items,
        page: 1,
        hasMore: result.hasMore,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  void selectTab(NotificationTab tab) {
    state = state.copyWith(selectedTab: tab, notifications: [], page: 1);
    fetchNotifications();
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final result = await ref
          .read(notificationRepositoryProvider)
          .getNotifications(
            page: state.page + 1,
            limit: 20,
            status: state.selectedTab == NotificationTab.unread
                ? 'unread'
                : 'read',
            search: state.searchQuery.trim().isEmpty
                ? null
                : state.searchQuery.trim(),
            category:
                state.selectedCategory == 'All' ||
                    state.selectedCategory == 'Unread'
                ? null
                : state.selectedCategory.toLowerCase(),
          );
      state = state.copyWith(
        notifications: [...state.notifications, ...result.items],
        page: state.page + 1,
        hasMore: result.hasMore,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, errorMessage: e.toString());
    }
  }

  Future<void> markAsRead(NotificationItem item) async {
    final repo = ref.read(notificationRepositoryProvider);
    try {
      await repo.markAsRead(item.id);
      state = state.copyWith(
        notifications: state.notifications
            .map((n) => n.id == item.id ? n.copyWith(isRead: true) : n)
            .toList(),
      );
      ref.invalidate(notificationCountProvider);
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }

  Future<void> markSectionAsRead(Iterable<NotificationItem> items) async {
    for (final item in items.where((item) => !item.isRead)) {
      await markAsRead(item);
    }
  }

  Timer? _searchDebouncer;

  void setSearchQuery(String query) {
    if (state.searchQuery == query) return;
    state = state.copyWith(searchQuery: query);

    _searchDebouncer?.cancel();
    _searchDebouncer = Timer(const Duration(milliseconds: 500), () {
      fetchNotifications();
    });
  }

  void applyCategoryFilter(String category) {
    state = state.copyWith(selectedCategory: category);
    fetchNotifications();
  }

  Future<void> markAllAsRead() async {
    try {
      state = state.copyWith(isMarkingAllAsRead: true);
      final repo = ref.read(notificationRepositoryProvider);
      await repo.markAllAsRead();

      final updated = state.notifications
          .map((item) => item.copyWith(isRead: true))
          .toList();
      state = state.copyWith(notifications: updated, isMarkingAllAsRead: false);
      ref.invalidate(notificationCountProvider);
    } catch (e) {
      state = state.copyWith(isMarkingAllAsRead: false);
      if (kDebugMode) {
        debugPrint('[NotificationListNotifier] markAllAsRead error: $e');
      }
    }
  }
}

final notificationListProvider =
    NotifierProvider.autoDispose<
      NotificationListNotifier,
      NotificationListState
    >(NotificationListNotifier.new);
