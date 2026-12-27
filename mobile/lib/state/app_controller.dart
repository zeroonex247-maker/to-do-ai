import 'dart:convert';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/billing_service.dart';
import '../services/local_store.dart';
import '../services/quick_add_parser.dart';

class AppController extends ChangeNotifier {
  final ApiClient api;
  final PlayBillingService billing;
  final LocalStore store;

  AppUser? user;
  bool loading = false;
  bool syncing = false;
  String? errorMessage;
  String? lastSyncedAt;
  String themeKey = 'light'; // light | dark | sage
  bool showUsd = false;
  int currentTab = 0;

  // Task view filters
  String activeView = 'today'; // today | upcoming | important | all | completed | list:<id>
  String statusFilter = 'all'; // all | active | done
  String sortBy = 'manual'; // manual | due | priority | alpha
  String searchQuery = '';

  List<TaskList> lists = [];
  List<TaskItem> tasks = [];
  List<HabitItem> habits = [];
  ConsistencySummary consistency = ConsistencySummary(todayKey: todayDateKey());
  Entitlements entitlements = const Entitlements();
  final Set<String> _frozenDates = {};
  final Map<String, int> _localFocusByDate = {};
  int _totalFocusMinutes = 0;

  TaskItem? _lastDeletedTask;
  int? _lastDeletedIndex;

  bool _hydrating = false;

  AppController({
    ApiClient? apiClient,
    PlayBillingService? billingService,
    LocalStore? localStore,
  })  : api = apiClient ?? ApiClient(),
        billing = billingService ?? PlayBillingService(),
        store = localStore ?? LocalStore();

  bool get isAuthenticated => user != null;
  bool get isPro => entitlements.isPro;

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (!_hydrating) {
      _persistNow();
    }
  }

  Future<void> hydrate() async {
    _hydrating = true;
    try {
      final data = await store.read();
      if (data == null) return;
      themeKey = (data['themeKey'] as String?) ?? 'light';
      final savedUrl = data['apiBaseUrl'] as String?;
      if (savedUrl != null && savedUrl.isNotEmpty) {
        api.baseUrl = savedUrl;
      }
      api.accessToken = data['accessToken'] as String?;
      api.refreshToken = data['refreshToken'] as String?;
      if (data['user'] is Map) {
        user = AppUser.fromJson(
          Map<String, dynamic>.from(data['user'] as Map),
          isDemo: data['userIsDemo'] as bool? ?? false,
        );
      }
      if (data['lists'] is List) {
        lists = (data['lists'] as List)
            .map((e) => TaskList.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['tasks'] is List) {
        tasks = (data['tasks'] as List)
            .map((e) => TaskItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['habits'] is List) {
        habits = (data['habits'] as List)
            .map((e) => HabitItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (data['entitlements'] is Map) {
        entitlements = Entitlements.fromJson(
          Map<String, dynamic>.from(data['entitlements'] as Map),
        );
      }
      if (data['frozenDates'] is List) {
        _frozenDates
          ..clear()
          ..addAll((data['frozenDates'] as List).map((e) => e.toString()));
      }
      _totalFocusMinutes = (data['totalFocusMinutes'] as num?)?.toInt() ?? 0;
      lastSyncedAt = data['lastSyncedAt'] as String?;
      if (user != null) {
        _recomputeLocalConsistency();
      }
    } catch (_) {
      // Ignore corrupt snapshot gracefully
    } finally {
      _hydrating = false;
    }
  }

  void _persistNow() {
    final snapshot = <String, dynamic>{
      'themeKey': themeKey,
      'apiBaseUrl': api.baseUrl,
      'accessToken': api.accessToken,
      'refreshToken': api.refreshToken,
      'user': user?.toJson(),
      'userIsDemo': user?.isDemo ?? false,
      'lists': lists.map((l) => l.toJson()).toList(),
      'tasks': tasks.map((t) => t.toJson()).toList(),
      'habits': habits.map((h) => h.toJson()).toList(),
      'entitlements': {
        'planId': entitlements.planId,
        'status': entitlements.status,
        'provider': entitlements.provider,
        'isPro': entitlements.isPro,
        'autoRenew': entitlements.autoRenew,
        'currentPeriodEnd': entitlements.currentPeriodEnd,
        'limits': {
          'maxCustomLists': entitlements.maxCustomLists,
          'heatmapDays': entitlements.heatmapDays,
          'monthlyStreakFreezes': entitlements.monthlyStreakFreezes,
        },
      },
      'frozenDates': _frozenDates.toList(),
      'totalFocusMinutes': _totalFocusMinutes,
      'lastSyncedAt': lastSyncedAt,
    };
    store.write(snapshot);
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }

  void setTab(int idx) {
    currentTab = idx;
    notifyListeners();
  }

  void setCurrencyUsd(bool usd) {
    showUsd = usd;
    notifyListeners();
  }

  void setApiBaseUrl(String url) {
    api.baseUrl = url.trim();
    notifyListeners();
  }

  Future<bool> setTheme(String key) async {
    if (key == 'sage' && !isPro) {
      errorMessage = 'Pro Sage editorial theme requires To-Do AI Pro.';
      notifyListeners();
      return false;
    }
    themeKey = key;
    if (user == null) {
      _introThemeChosen = true;
    } else {
      user = user!.copyWith(theme: key);
      if (!user!.isDemo) {
        try {
          await api.request('PATCH', '/api/me', body: {'theme': key});
        } catch (_) {}
      }
    }
    notifyListeners();
    return true;
  }

  Future<void> setDailyGoal(int goal) async {
    final g = goal.clamp(1, 20);
    if (user != null) {
      user = user!.copyWith(dailyGoal: g);
      if (!user!.isDemo) {
        try {
          await api.request('PATCH', '/api/me', body: {'dailyGoal': g});
        } catch (_) {}
      }
    }
    _recomputeLocalConsistency();
    notifyListeners();
  }

  // ---------------- AUTH ----------------

  Future<bool> login(String email, String password) async {
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final resp = await api.request('POST', '/api/auth/login', body: {
        'email': email.trim(),
        'password': password,
        'deviceLabel': 'android',
      });
      await _applyAuthResponse(resp);
      await syncNow();
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> register(String name, String email, String password) async {
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final resp = await api.request('POST', '/api/auth/register', body: {
        'displayName': name.trim(),
        'email': email.trim(),
        'password': password,
        'timezone': 'Asia/Kolkata',
      });
      await _applyAuthResponse(resp);
      await syncNow();
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  bool _introThemeChosen = false;

  Future<void> _applyAuthResponse(Map<String, dynamic> resp) async {
    api.accessToken = resp['accessToken'] as String?;
    api.refreshToken = resp['refreshToken'] as String?;
    final loadedUser =
        AppUser.fromJson(Map<String, dynamic>.from(resp['user'] as Map));
    entitlements = Entitlements.fromJson(
        Map<String, dynamic>.from(resp['entitlements'] as Map? ?? {}));
    if (_introThemeChosen && (themeKey == 'light' || themeKey == 'dark')) {
      user = loadedUser.copyWith(theme: themeKey);
      _introThemeChosen = false;
      try {
        await api.request('PATCH', '/api/me', body: {'theme': themeKey});
      } catch (_) {}
    } else {
      user = loadedUser;
      themeKey = loadedUser.theme;
    }
  }

  void enterOfflineDemo() {
    errorMessage = null;
    final now = DateTime.now().toIso8601String();
    final today = todayDateKey();
    final tomorrow = offsetDateKey(1);

    final selectedTheme = themeKey;
    user = AppUser(
      id: 'usr_demo',
      email: 'aarav@todoai.app',
      displayName: 'Aarav',
      timezone: 'Asia/Kolkata',
      theme: selectedTheme,
      dailyGoal: 3,
      isDemo: true,
    );
    themeKey = selectedTheme;
    entitlements = const Entitlements();

    lists = [
      TaskList(id: 'inbox', name: 'Inbox', color: '#6B7280', isSystem: true, sortOrder: 0, updatedAt: now),
      TaskList(id: 'personal', name: 'Personal', color: '#3A7D5C', sortOrder: 1, updatedAt: now),
      TaskList(id: 'work', name: 'Work', color: '#C84B31', sortOrder: 2, updatedAt: now),
      TaskList(id: 'study', name: 'Study', color: '#3B6E8C', sortOrder: 3, updatedAt: now),
    ];

    tasks = [
      TaskItem(
        id: 't1',
        listId: 'work',
        title: 'Finalize Android Play Store listing & screenshots',
        notes: 'Check Data Safety declaration and privacy policy link.',
        important: true,
        priority: 'high',
        dueDate: today,
        dueTime: '10:30',
        subtasks: const [
          Subtask(id: 's1', title: 'Review icon & feature graphic', completed: true),
          Subtask(id: 's2', title: 'Verify sandbox Play Billing flow', completed: false),
          Subtask(id: 's3', title: 'Upload release .aab to Internal Testing', completed: false),
        ],
        sortOrder: 0,
        createdAt: now,
        updatedAt: now,
      ),
      TaskItem(
        id: 't2',
        listId: 'personal',
        title: 'Evening walk & screen-free wind down',
        notes: 'Keep the 11-day consistency streak alive.',
        priority: 'medium',
        dueDate: today,
        dueTime: '18:30',
        recurrence: 'daily',
        sortOrder: 1,
        createdAt: now,
        updatedAt: now,
      ),
      TaskItem(
        id: 't3',
        listId: 'study',
        title: 'Read 25 pages of Atomic Habits',
        completed: true,
        completedAt: now,
        priority: 'low',
        dueDate: today,
        sortOrder: 2,
        createdAt: now,
        updatedAt: now,
      ),
      TaskItem(
        id: 't4',
        listId: 'work',
        title: 'Test JWT refresh rotation & RTDN webhook',
        priority: 'high',
        dueDate: tomorrow,
        dueTime: '14:00',
        sortOrder: 3,
        createdAt: now,
        updatedAt: now,
      ),
      TaskItem(
        id: 't5',
        listId: 'inbox',
        title: 'Backup weekly task archive to JSON',
        priority: 'low',
        dueDate: offsetDateKey(3),
        sortOrder: 4,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final last7 = List.generate(7, (i) => offsetDateKey(i - 6));
    habits = [
      HabitItem(
        id: 'h1',
        title: 'Morning top-3 planning',
        color: '#C84B31',
        icon: 'sun',
        completedToday: true,
        streak: 11,
        last7: last7.map((d) => HabitDayDot(dateKey: d, done: true)).toList(),
      ),
      HabitItem(
        id: 'h2',
        title: '25-min deep focus block',
        color: '#3A7D5C',
        icon: 'timer',
        completedToday: false,
        streak: 6,
        last7: last7
            .asMap()
            .entries
            .map((e) => HabitDayDot(dateKey: e.value, done: e.key < 6))
            .toList(),
      ),
      HabitItem(
        id: 'h3',
        title: 'Evening shutdown review',
        color: '#3B6E8C',
        icon: 'moon',
        completedToday: false,
        streak: 4,
        last7: last7
            .asMap()
            .entries
            .map((e) => HabitDayDot(dateKey: e.value, done: e.key >= 2 && e.key < 6))
            .toList(),
      ),
    ];

    _totalFocusMinutes = 145;
    _frozenDates
      ..clear()
      ..add(offsetDateKey(-5));
    lastSyncedAt = 'Local preview mode';
    _recomputeLocalConsistency();
    notifyListeners();
  }

  Future<void> logout() async {
    if (user != null && !user!.isDemo && api.refreshToken != null) {
      try {
        await api.request('POST', '/api/auth/logout',
            body: {'refreshToken': api.refreshToken});
      } catch (_) {}
    }
    api.accessToken = null;
    api.refreshToken = null;
    user = null;
    lists = [];
    tasks = [];
    habits = [];
    entitlements = const Entitlements();
    currentTab = 0;
    notifyListeners();
  }

  Future<bool> deleteAccount() async {
    if (user == null) return false;
    if (!user!.isDemo) {
      try {
        await api.request('DELETE', '/api/me');
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
        return false;
      }
    }
    await logout();
    return true;
  }

  // ---------------- SYNC ----------------

  Future<void> syncNow() async {
    if (user == null || user!.isDemo) {
      lastSyncedAt = 'Preview (offline)';
      notifyListeners();
      return;
    }
    syncing = true;
    notifyListeners();
    try {
      final resp = await api.request('POST', '/api/sync', body: {
        'lists': lists.map((l) => l.toJson()).toList(),
        'tasks': tasks.map((t) => t.toJson()).toList(),
      });
      lists = (resp['lists'] as List<dynamic>)
          .map((e) => TaskList.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      tasks = (resp['tasks'] as List<dynamic>)
          .map((e) => TaskItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      habits = (resp['habits'] as List<dynamic>)
          .map((e) => HabitItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      consistency = ConsistencySummary.fromJson(
          Map<String, dynamic>.from(resp['consistency'] as Map));
      entitlements = Entitlements.fromJson(
          Map<String, dynamic>.from(resp['entitlements'] as Map));
      lastSyncedAt = DateTime.now().toIso8601String();
    } on ApiException catch (e) {
      errorMessage = e.message;
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  // ---------------- TASKS & LISTS ----------------

  void setView(String view) {
    activeView = view;
    notifyListeners();
  }

  void setStatusFilter(String filter) {
    statusFilter = filter;
    notifyListeners();
  }

  void setSortBy(String sort) {
    sortBy = sort;
    notifyListeners();
  }

  void setSearchQuery(String q) {
    searchQuery = q;
    notifyListeners();
  }

  List<TaskItem> get filteredTasks {
    final today = todayDateKey();
    final q = searchQuery.trim().toLowerCase();

    var list = tasks.where((t) {
      if (q.isNotEmpty) {
        final matchTitle = t.title.toLowerCase().contains(q);
        final matchNotes = t.notes.toLowerCase().contains(q);
        if (!matchTitle && !matchNotes) return false;
      }

      if (activeView == 'today') {
        if (t.dueDate != today && !t.completed) {
          if (t.dueDate != null && t.dueDate!.compareTo(today) < 0) {
            return true; // overdue stays visible in Today
          }
          return false;
        }
        if (t.dueDate != today && t.completed) return false;
      } else if (activeView == 'upcoming') {
        if (t.dueDate == null || t.dueDate!.compareTo(today) <= 0) return false;
      } else if (activeView == 'important') {
        if (!t.important) return false;
      } else if (activeView == 'completed') {
        return t.completed;
      } else if (activeView.startsWith('list:')) {
        final listId = activeView.substring(5);
        if (t.listId != listId) return false;
      }

      if (statusFilter == 'active' && t.completed) return false;
      if (statusFilter == 'done' && !t.completed) return false;
      return true;
    }).toList();

    const prioRank = {'high': 0, 'medium': 1, 'low': 2};
    if (sortBy == 'priority') {
      list.sort((a, b) =>
          (prioRank[a.priority] ?? 1).compareTo(prioRank[b.priority] ?? 1));
    } else if (sortBy == 'due') {
      list.sort((a, b) =>
          (a.dueDate ?? '9999-99-99').compareTo(b.dueDate ?? '9999-99-99'));
    } else if (sortBy == 'alpha') {
      list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    } else {
      list.sort((a, b) {
        if (a.completed != b.completed) return a.completed ? 1 : -1;
        return a.sortOrder.compareTo(b.sortOrder);
      });
    }
    return list;
  }

  int countForView(String view) {
    final today = todayDateKey();
    if (view == 'today') {
      return tasks
          .where((t) =>
              !t.completed &&
              t.dueDate != null &&
              t.dueDate!.compareTo(today) <= 0)
          .length;
    }
    if (view == 'upcoming') {
      return tasks
          .where((t) =>
              !t.completed &&
              t.dueDate != null &&
              t.dueDate!.compareTo(today) > 0)
          .length;
    }
    if (view == 'important') {
      return tasks.where((t) => !t.completed && t.important).length;
    }
    if (view == 'completed') {
      return tasks.where((t) => t.completed).length;
    }
    return tasks.where((t) => !t.completed).length;
  }

  Future<void> quickAddTask(String rawInput) async {
    final parsed = QuickAddParser.parse(rawInput, lists);
    if (parsed.title.isEmpty) return;

    final now = DateTime.now().toIso8601String();
    final defaultListId = activeView.startsWith('list:')
        ? activeView.substring(5)
        : (lists.isNotEmpty ? lists.first.id : 'inbox');
    final defaultDue = activeView == 'today'
        ? todayDateKey()
        : activeView == 'upcoming'
            ? offsetDateKey(1)
            : null;

    final item = TaskItem(
      id: 'tsk_${DateTime.now().microsecondsSinceEpoch}',
      listId: parsed.listId ?? defaultListId,
      title: parsed.title,
      priority: parsed.priority ?? 'medium',
      important: parsed.important || activeView == 'important',
      dueDate: parsed.dueDate ?? defaultDue,
      dueTime: parsed.dueTime,
      recurrence: parsed.recurrence,
      sortOrder: 0,
      createdAt: now,
      updatedAt: now,
    );

    tasks = [item, ...tasks.map((t) => t.copyWith(sortOrder: t.sortOrder + 1))];
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        await api.request('POST', '/api/tasks', body: item.toJson());
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
      }
    }
  }

  Future<void> toggleTaskCompleted(TaskItem task) async {
    final nextDone = !task.completed;
    final updated = task.copyWith(
      completed: nextDone,
      completedAt: nextDone ? DateTime.now().toIso8601String() : null,
    );
    tasks = tasks.map((t) => t.id == task.id ? updated : t).toList();
    if (user?.isDemo == true) {
      _recomputeLocalConsistency();
    }
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        await api.request('PATCH', '/api/tasks/${task.id}',
            body: {'completed': nextDone});
        await _refreshConsistencyFromApi();
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
      }
    }
  }

  Future<void> updateTask(TaskItem updated) async {
    tasks = tasks
        .map((t) => t.id == updated.id
            ? updated.copyWith(updatedAt: DateTime.now().toIso8601String())
            : t)
        .toList();
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        await api.request('PATCH', '/api/tasks/${updated.id}',
            body: updated.toJson());
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
      }
    }
  }

  Future<void> deleteTask(TaskItem task) async {
    final idx = tasks.indexWhere((t) => t.id == task.id);
    if (idx == -1) return;
    _lastDeletedTask = task;
    _lastDeletedIndex = idx;
    tasks = List.of(tasks)..removeAt(idx);
    if (user?.isDemo == true) _recomputeLocalConsistency();
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        await api.request('DELETE', '/api/tasks/${task.id}');
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
      }
    }
  }

  Future<void> undoDelete() async {
    if (_lastDeletedTask == null) return;
    final task = _lastDeletedTask!;
    final idx = (_lastDeletedIndex ?? 0).clamp(0, tasks.length);
    tasks = List.of(tasks)..insert(idx, task);
    _lastDeletedTask = null;
    _lastDeletedIndex = null;
    if (user?.isDemo == true) _recomputeLocalConsistency();
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        await api.request('POST', '/api/tasks', body: task.toJson());
      } catch (_) {}
    }
  }

  Future<bool> createList(String name, String color) async {
    final customCount = lists.where((l) => !l.isSystem).length;
    if (customCount >= entitlements.maxCustomLists) {
      errorMessage =
          'Free plan includes ${entitlements.maxCustomLists} custom lists. Upgrade to Pro for unlimited lists.';
      notifyListeners();
      return false;
    }
    final list = TaskList(
      id: 'lst_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      color: color,
      sortOrder: lists.length,
      updatedAt: DateTime.now().toIso8601String(),
    );
    lists = [...lists, list];
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        await api.request('POST', '/api/lists', body: list.toJson());
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
        return false;
      }
    }
    return true;
  }

  // ---------------- CONSISTENCY, HABITS & FOCUS ----------------

  Future<void> toggleHabit(HabitItem habit) async {
    final nextDone = !habit.completedToday;
    final nextStreak = nextDone ? habit.streak + 1 : max(0, habit.streak - 1);
    final updatedDots = List<HabitDayDot>.from(habit.last7);
    if (updatedDots.isNotEmpty) {
      updatedDots[updatedDots.length - 1] = HabitDayDot(
        dateKey: updatedDots.last.dateKey,
        done: nextDone,
      );
    }

    habits = habits
        .map((h) => h.id == habit.id
            ? HabitItem(
                id: h.id,
                title: h.title,
                color: h.color,
                icon: h.icon,
                frequency: h.frequency,
                completedToday: nextDone,
                streak: nextStreak,
                last7: updatedDots,
              )
            : h)
        .toList();
    if (user?.isDemo == true) _recomputeLocalConsistency();
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        final resp = await api
            .request('POST', '/api/habits/${habit.id}/toggle', body: {});
        habits = (resp['habits'] as List<dynamic>)
            .map((e) => HabitItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        consistency = ConsistencySummary.fromJson(
            Map<String, dynamic>.from(resp['consistency'] as Map));
        notifyListeners();
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
      }
    }
  }

  Future<void> addHabit(String title, String color) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    final last7 = List.generate(7, (i) => offsetDateKey(i - 6));
    final habit = HabitItem(
      id: 'hab_${DateTime.now().millisecondsSinceEpoch}',
      title: clean,
      color: color,
      last7: last7.map((d) => HabitDayDot(dateKey: d, done: false)).toList(),
    );
    habits = [...habits, habit];
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        final resp = await api.request('POST', '/api/habits',
            body: {'title': clean, 'color': color});
        habits = (resp['habits'] as List<dynamic>)
            .map((e) => HabitItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        notifyListeners();
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
      }
    }
  }

  Future<bool> useStreakFreeze() async {
    final today = todayDateKey();
    if (_frozenDates.contains(today) || consistency.todayFrozen) return true;
    if (consistency.freezesRemaining <= 0) {
      errorMessage = isPro
          ? 'All streak freezes used this month.'
          : 'Free tier includes 1 streak freeze/month. Upgrade to Pro for 3!';
      notifyListeners();
      return false;
    }

    if (user != null && !user!.isDemo) {
      try {
        final resp = await api.request('POST', '/api/consistency/freeze',
            body: {'dateKey': today});
        consistency = ConsistencySummary.fromJson(resp);
        notifyListeners();
        return true;
      } on ApiException catch (e) {
        errorMessage = e.message;
        notifyListeners();
        return false;
      }
    }

    _frozenDates.add(today);
    _recomputeLocalConsistency();
    notifyListeners();
    return true;
  }

  Future<void> logFocusSession(int minutes, {String? taskId}) async {
    final today = todayDateKey();
    _totalFocusMinutes += minutes;
    _localFocusByDate[today] = (_localFocusByDate[today] ?? 0) + minutes;
    if (user?.isDemo == true) {
      _recomputeLocalConsistency();
    }
    notifyListeners();

    if (user != null && !user!.isDemo) {
      try {
        final resp = await api.request('POST', '/api/focus/complete', body: {
          'durationMinutes': minutes,
          'taskId': taskId ?? 'general',
          'dateKey': today,
        });
        consistency = ConsistencySummary.fromJson(
            Map<String, dynamic>.from(resp['consistency'] as Map));
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> _refreshConsistencyFromApi() async {
    try {
      final resp = await api.request('GET', '/api/consistency/summary');
      consistency = ConsistencySummary.fromJson(resp);
    } catch (_) {}
  }

  void _recomputeLocalConsistency() {
    final today = todayDateKey();
    final goal = user?.dailyGoal ?? 3;
    final daysCount = entitlements.heatmapDays; // 28 free, 112 pro
    final doneTasksToday = tasks.where((t) => t.completed).length;
    final doneHabitsToday = habits.where((h) => h.completedToday).length;
    final todayCount = doneTasksToday + doneHabitsToday;

    // Seed deterministic historical heatmap so the preview feels rich and realistic
    final heatmap = <HeatmapDay>[];
    final rng = Random(42);
    for (var i = daysCount - 1; i >= 0; i--) {
      final key = offsetDateKey(-i);
      final isFrozen = _frozenDates.contains(key);
      int count;
      if (i == 0) {
        count = todayCount;
      } else if (i <= 10) {
        count = isFrozen ? 0 : (1 + rng.nextInt(4));
      } else {
        final roll = rng.nextDouble();
        count = roll < 0.18 ? 0 : 1 + rng.nextInt(5);
      }
      final level = isFrozen && count == 0
          ? -1
          : count >= goal + 2
              ? 4
              : count >= goal
                  ? 3
                  : count >= 2
                      ? 2
                      : count == 1
                          ? 1
                          : 0;
      heatmap.add(HeatmapDay(
        dateKey: key,
        count: count,
        tasks: i == 0 ? doneTasksToday : (count * 0.7).round(),
        habits: i == 0 ? doneHabitsToday : (count * 0.3).floor(),
        focusMinutes: _localFocusByDate[key] ?? (count >= 3 ? 25 : 0),
        frozen: isFrozen,
        goalMet: count >= goal,
        level: level,
      ));
    }

    var currentStreak = 0;
    for (var i = heatmap.length - 1; i >= 0; i--) {
      if (heatmap[i].count > 0 || heatmap[i].frozen) {
        currentStreak++;
      } else if (i == heatmap.length - 1) {
        continue; // allow today not completed yet
      } else {
        break;
      }
    }

    final last7 = heatmap.length >= 7
        ? heatmap.sublist(heatmap.length - 7)
        : heatmap;
    const dayLetters = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final bars = last7.map((d) {
      final dt = DateTime.tryParse(d.dateKey) ?? DateTime.now();
      return WeeklyBar(
        dateKey: d.dateKey,
        day: dayLetters[(dt.weekday - 1).clamp(0, 6)],
        count: d.count,
        goalMet: d.goalMet,
        frozen: d.frozen,
      );
    }).toList();
    final consistentDays = bars.where((b) => b.count > 0 || b.frozen).length;
    final usedFreezes = _frozenDates.length;
    final allowedFreezes = entitlements.monthlyStreakFreezes;

    consistency = ConsistencySummary(
      todayKey: today,
      dailyGoal: goal,
      completedToday: todayCount,
      currentStreak: currentStreak,
      longestStreak: max(currentStreak, 14),
      weeklyConsistencyPct: ((consistentDays / max(1, bars.length)) * 100).round(),
      consistentDaysLast7: consistentDays,
      totalCompletedTasks: 68 + doneTasksToday,
      totalFocusMinutes: _totalFocusMinutes,
      bestDay: 'Wed',
      freezesUsed: usedFreezes,
      freezesAllowed: allowedFreezes,
      freezesRemaining: max(0, allowedFreezes - usedFreezes),
      todayFrozen: _frozenDates.contains(today),
      weeklyBars: bars,
      heatmap: heatmap,
    );
  }

  // ---------------- BILLING & PRO ----------------

  Future<bool> purchasePlan(BillingPlan plan) async {
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final res = await billing.purchase(plan.playProductId ?? plan.id);
      if (!res.success || res.purchaseToken == null) {
        errorMessage = res.error ?? 'Purchase was not completed.';
        return false;
      }

      if (user != null && !user!.isDemo) {
        final verified = await api.request('POST', '/api/billing/verify', body: {
          'productId': plan.playProductId ?? plan.id,
          'purchaseToken': res.purchaseToken,
          'packageName': 'com.todoai.app',
        });
        entitlements = Entitlements.fromJson(
            Map<String, dynamic>.from(verified['entitlements'] as Map));
        await _refreshConsistencyFromApi();
      } else {
        entitlements = Entitlements(
          planId: plan.id,
          status: plan.trialDays > 0 ? 'trialing' : 'active',
          provider: 'google_play_sandbox',
          isPro: true,
          autoRenew: plan.id != 'pro_lifetime' && plan.id != 'pro_trial_7d',
          maxCustomLists: 999,
          heatmapDays: 112,
          monthlyStreakFreezes: 3,
        );
        _recomputeLocalConsistency();
      }
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> cancelSubscription() async {
    if (user != null && !user!.isDemo) {
      try {
        final resp = await api.request('POST', '/api/billing/cancel');
        entitlements = Entitlements.fromJson(
            Map<String, dynamic>.from(resp['entitlements'] as Map));
        notifyListeners();
        return;
      } catch (_) {}
    }
    entitlements = Entitlements(
      planId: entitlements.planId,
      status: 'canceled',
      provider: entitlements.provider,
      isPro: entitlements.isPro,
      autoRenew: false,
      maxCustomLists: entitlements.maxCustomLists,
      heatmapDays: entitlements.heatmapDays,
      monthlyStreakFreezes: entitlements.monthlyStreakFreezes,
    );
    notifyListeners();
  }

  String exportJsonSnapshot() {
    return const JsonEncoder.withIndent('  ').convert({
      'exportedAt': DateTime.now().toIso8601String(),
      'user': user?.toJson(),
      'lists': lists.map((l) => l.toJson()).toList(),
      'tasks': tasks.map((t) => t.toJson()).toList(),
      'habits': habits.map((h) => h.toJson()).toList(),
    });
  }
}
