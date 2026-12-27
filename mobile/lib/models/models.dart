class AppUser {
  final String id;
  final String email;
  final String displayName;
  final String timezone;
  final String theme;
  final int dailyGoal;
  final String reminderTime;
  final bool isDemo;

  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    this.timezone = 'Asia/Kolkata',
    this.theme = 'light',
    this.dailyGoal = 3,
    this.reminderTime = '09:00',
    this.isDemo = false,
  });

  factory AppUser.fromJson(Map<String, dynamic> j, {bool isDemo = false}) =>
      AppUser(
        id: j['id'] as String? ?? 'usr_local',
        email: j['email'] as String? ?? 'guest@todoai.local',
        displayName: j['displayName'] as String? ?? 'Creator',
        timezone: j['timezone'] as String? ?? 'Asia/Kolkata',
        theme: j['theme'] as String? ?? 'light',
        dailyGoal: (j['dailyGoal'] as num?)?.toInt() ?? 3,
        reminderTime: j['reminderTime'] as String? ?? '09:00',
        isDemo: isDemo,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'displayName': displayName,
        'timezone': timezone,
        'theme': theme,
        'dailyGoal': dailyGoal,
        'reminderTime': reminderTime,
      };

  AppUser copyWith({
    String? displayName,
    String? theme,
    int? dailyGoal,
    String? reminderTime,
  }) =>
      AppUser(
        id: id,
        email: email,
        displayName: displayName ?? this.displayName,
        timezone: timezone,
        theme: theme ?? this.theme,
        dailyGoal: dailyGoal ?? this.dailyGoal,
        reminderTime: reminderTime ?? this.reminderTime,
        isDemo: isDemo,
      );
}

class TaskList {
  final String id;
  final String name;
  final String color;
  final bool isSystem;
  final int sortOrder;
  final String updatedAt;

  const TaskList({
    required this.id,
    required this.name,
    required this.color,
    this.isSystem = false,
    this.sortOrder = 0,
    required this.updatedAt,
  });

  factory TaskList.fromJson(Map<String, dynamic> j) => TaskList(
        id: j['id'] as String,
        name: j['name'] as String,
        color: j['color'] as String? ?? '#6B7280',
        isSystem: j['isSystem'] as bool? ?? false,
        sortOrder: (j['sortOrder'] as num?)?.toInt() ?? 0,
        updatedAt: j['updatedAt'] as String? ?? DateTime.now().toIso8601String(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'isSystem': isSystem,
        'sortOrder': sortOrder,
        'updatedAt': updatedAt,
      };
}

class Subtask {
  final String id;
  final String title;
  final bool completed;

  const Subtask({
    required this.id,
    required this.title,
    this.completed = false,
  });

  factory Subtask.fromJson(Map<String, dynamic> j) => Subtask(
        id: j['id'] as String,
        title: j['title'] as String,
        completed: j['completed'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'completed': completed,
      };

  Subtask copyWith({String? title, bool? completed}) => Subtask(
        id: id,
        title: title ?? this.title,
        completed: completed ?? this.completed,
      );
}

class TaskItem {
  final String id;
  final String listId;
  final String title;
  final String notes;
  final bool completed;
  final String? completedAt;
  final bool important;
  final String priority; // low | medium | high
  final String? dueDate; // YYYY-MM-DD
  final String? dueTime; // HH:MM
  final String recurrence; // none | daily | weekdays | weekly
  final List<Subtask> subtasks;
  final int sortOrder;
  final String createdAt;
  final String updatedAt;

  const TaskItem({
    required this.id,
    required this.listId,
    required this.title,
    this.notes = '',
    this.completed = false,
    this.completedAt,
    this.important = false,
    this.priority = 'medium',
    this.dueDate,
    this.dueTime,
    this.recurrence = 'none',
    this.subtasks = const [],
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TaskItem.fromJson(Map<String, dynamic> j) => TaskItem(
        id: j['id'] as String,
        listId: j['listId'] as String? ?? 'inbox',
        title: j['title'] as String,
        notes: j['notes'] as String? ?? '',
        completed: j['completed'] as bool? ?? false,
        completedAt: j['completedAt'] as String?,
        important: j['important'] as bool? ?? false,
        priority: j['priority'] as String? ?? 'medium',
        dueDate: j['dueDate'] as String?,
        dueTime: j['dueTime'] as String?,
        recurrence: j['recurrence'] as String? ?? 'none',
        subtasks: (j['subtasks'] as List<dynamic>? ?? [])
            .map((e) => Subtask.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        sortOrder: (j['sortOrder'] as num?)?.toInt() ?? 0,
        createdAt: j['createdAt'] as String? ?? DateTime.now().toIso8601String(),
        updatedAt: j['updatedAt'] as String? ?? DateTime.now().toIso8601String(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'listId': listId,
        'title': title,
        'notes': notes,
        'completed': completed,
        'completedAt': completedAt,
        'important': important,
        'priority': priority,
        'dueDate': dueDate,
        'dueTime': dueTime,
        'recurrence': recurrence,
        'subtasks': subtasks.map((s) => s.toJson()).toList(),
        'sortOrder': sortOrder,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  TaskItem copyWith({
    String? listId,
    String? title,
    String? notes,
    bool? completed,
    String? completedAt,
    bool? important,
    String? priority,
    Object? dueDate = _sentinel,
    Object? dueTime = _sentinel,
    String? recurrence,
    List<Subtask>? subtasks,
    int? sortOrder,
    String? updatedAt,
  }) =>
      TaskItem(
        id: id,
        listId: listId ?? this.listId,
        title: title ?? this.title,
        notes: notes ?? this.notes,
        completed: completed ?? this.completed,
        completedAt: completedAt ?? this.completedAt,
        important: important ?? this.important,
        priority: priority ?? this.priority,
        dueDate: dueDate == _sentinel ? this.dueDate : dueDate as String?,
        dueTime: dueTime == _sentinel ? this.dueTime : dueTime as String?,
        recurrence: recurrence ?? this.recurrence,
        subtasks: subtasks ?? this.subtasks,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now().toIso8601String(),
      );
}

const Object _sentinel = Object();

class HabitDayDot {
  final String dateKey;
  final bool done;

  const HabitDayDot({required this.dateKey, required this.done});

  factory HabitDayDot.fromJson(Map<String, dynamic> j) => HabitDayDot(
        dateKey: j['dateKey'] as String,
        done: j['done'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {'dateKey': dateKey, 'done': done};
}

class HabitItem {
  final String id;
  final String title;
  final String color;
  final String icon;
  final String frequency;
  final bool completedToday;
  final int streak;
  final List<HabitDayDot> last7;

  const HabitItem({
    required this.id,
    required this.title,
    required this.color,
    this.icon = 'flame',
    this.frequency = 'daily',
    this.completedToday = false,
    this.streak = 0,
    this.last7 = const [],
  });

  factory HabitItem.fromJson(Map<String, dynamic> j) => HabitItem(
        id: j['id'] as String,
        title: j['title'] as String,
        color: j['color'] as String? ?? '#3A7D5C',
        icon: j['icon'] as String? ?? 'flame',
        frequency: j['frequency'] as String? ?? 'daily',
        completedToday: j['completedToday'] as bool? ?? false,
        streak: (j['streak'] as num?)?.toInt() ?? 0,
        last7: (j['last7'] as List<dynamic>? ?? [])
            .map((e) =>
                HabitDayDot.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'color': color,
        'icon': icon,
        'frequency': frequency,
        'completedToday': completedToday,
        'streak': streak,
        'last7': last7.map((d) => d.toJson()).toList(),
      };
}

class HeatmapDay {
  final String dateKey;
  final int count;
  final int tasks;
  final int habits;
  final int focusMinutes;
  final bool frozen;
  final bool goalMet;
  final int level; // -1 freeze, 0..4 intensity

  const HeatmapDay({
    required this.dateKey,
    this.count = 0,
    this.tasks = 0,
    this.habits = 0,
    this.focusMinutes = 0,
    this.frozen = false,
    this.goalMet = false,
    this.level = 0,
  });

  factory HeatmapDay.fromJson(Map<String, dynamic> j) => HeatmapDay(
        dateKey: j['dateKey'] as String,
        count: (j['count'] as num?)?.toInt() ?? 0,
        tasks: (j['tasks'] as num?)?.toInt() ?? 0,
        habits: (j['habits'] as num?)?.toInt() ?? 0,
        focusMinutes: (j['focusMinutes'] as num?)?.toInt() ?? 0,
        frozen: j['frozen'] as bool? ?? false,
        goalMet: j['goalMet'] as bool? ?? false,
        level: (j['level'] as num?)?.toInt() ?? 0,
      );
}

class WeeklyBar {
  final String dateKey;
  final String day;
  final int count;
  final bool goalMet;
  final bool frozen;

  const WeeklyBar({
    required this.dateKey,
    required this.day,
    required this.count,
    this.goalMet = false,
    this.frozen = false,
  });

  factory WeeklyBar.fromJson(Map<String, dynamic> j) => WeeklyBar(
        dateKey: j['dateKey'] as String,
        day: j['day'] as String,
        count: (j['count'] as num?)?.toInt() ?? 0,
        goalMet: j['goalMet'] as bool? ?? false,
        frozen: j['frozen'] as bool? ?? false,
      );
}

class ConsistencySummary {
  final String todayKey;
  final int dailyGoal;
  final int completedToday;
  final int currentStreak;
  final int longestStreak;
  final int weeklyConsistencyPct;
  final int consistentDaysLast7;
  final int totalCompletedTasks;
  final int totalFocusMinutes;
  final String? bestDay;
  final int freezesUsed;
  final int freezesAllowed;
  final int freezesRemaining;
  final bool todayFrozen;
  final List<WeeklyBar> weeklyBars;
  final List<HeatmapDay> heatmap;

  const ConsistencySummary({
    required this.todayKey,
    this.dailyGoal = 3,
    this.completedToday = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.weeklyConsistencyPct = 0,
    this.consistentDaysLast7 = 0,
    this.totalCompletedTasks = 0,
    this.totalFocusMinutes = 0,
    this.bestDay,
    this.freezesUsed = 0,
    this.freezesAllowed = 1,
    this.freezesRemaining = 1,
    this.todayFrozen = false,
    this.weeklyBars = const [],
    this.heatmap = const [],
  });

  factory ConsistencySummary.fromJson(Map<String, dynamic> j) {
    final freezes = Map<String, dynamic>.from(j['freezes'] as Map? ?? {});
    return ConsistencySummary(
      todayKey: j['todayKey'] as String? ?? todayDateKey(),
      dailyGoal: (j['dailyGoal'] as num?)?.toInt() ?? 3,
      completedToday: (j['completedToday'] as num?)?.toInt() ?? 0,
      currentStreak: (j['currentStreak'] as num?)?.toInt() ?? 0,
      longestStreak: (j['longestStreak'] as num?)?.toInt() ?? 0,
      weeklyConsistencyPct: (j['weeklyConsistencyPct'] as num?)?.toInt() ?? 0,
      consistentDaysLast7: (j['consistentDaysLast7'] as num?)?.toInt() ?? 0,
      totalCompletedTasks: (j['totalCompletedTasks'] as num?)?.toInt() ?? 0,
      totalFocusMinutes: (j['totalFocusMinutes'] as num?)?.toInt() ?? 0,
      bestDay: j['bestDay'] as String?,
      freezesUsed: (freezes['usedThisMonth'] as num?)?.toInt() ?? 0,
      freezesAllowed: (freezes['allowedPerMonth'] as num?)?.toInt() ?? 1,
      freezesRemaining: (freezes['remainingThisMonth'] as num?)?.toInt() ?? 1,
      todayFrozen: freezes['todayFrozen'] as bool? ?? false,
      weeklyBars: (j['weeklyBars'] as List<dynamic>? ?? [])
          .map((e) => WeeklyBar.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      heatmap: (j['heatmap'] as List<dynamic>? ?? [])
          .map((e) => HeatmapDay.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class BillingPlan {
  final String id;
  final String? playProductId;
  final String name;
  final String tagline;
  final int priceInr;
  final double priceUsd;
  final int trialDays;
  final String? badge;
  final List<String> features;

  const BillingPlan({
    required this.id,
    this.playProductId,
    required this.name,
    required this.tagline,
    required this.priceInr,
    required this.priceUsd,
    this.trialDays = 0,
    this.badge,
    this.features = const [],
  });

  static const defaults = <BillingPlan>[
    BillingPlan(
      id: 'pro_trial_7d',
      playProductId: 'todoai_pro_trial_7d',
      name: '7-Day Trial Pass',
      tagline: 'Full Pro access for 7 days (one-time)',
      priceInr: 50,
      priceUsd: 0.99,
      badge: '7-Day Intro',
      features: [
        'Full Pro consistency hub for 7 days',
        '16-week heatmap & 3 streak freezes',
        'Pro Sage editorial theme',
        'No auto-renewal',
      ],
    ),
    BillingPlan(
      id: 'pro_monthly',
      playProductId: 'todoai_pro_monthly',
      name: 'Pro Monthly',
      tagline: 'Full consistency engine & analytics',
      priceInr: 49,
      priceUsd: 0.99,
      badge: 'Popular',
      features: [
        'Unlimited custom lists',
        '16-week & yearly consistency heatmap',
        '3 streak freezes every month',
        'Pomodoro focus analytics & insights',
        'Pro Sage editorial theme',
      ],
    ),
    BillingPlan(
      id: 'pro_yearly',
      playProductId: 'todoai_pro_yearly',
      name: 'Pro Yearly',
      tagline: 'Best value — save 24% vs ₹49/mo',
      priceInr: 449,
      priceUsd: 8.99,
      badge: 'Best Value',
      features: [
        'Everything in Pro Monthly',
        'Save 24% vs monthly billing',
      ],
    ),
    BillingPlan(
      id: 'pro_lifetime',
      playProductId: 'todoai_pro_lifetime',
      name: 'Lifetime',
      tagline: 'Pay once, own Pro forever',
      priceInr: 1499,
      priceUsd: 29.99,
      badge: 'One-Time',
      features: [
        'Everything in Pro forever',
        'No recurring charges',
        'All future consistency upgrades',
      ],
    ),
  ];
}

class Entitlements {
  final String planId;
  final String status;
  final String provider;
  final bool isPro;
  final bool autoRenew;
  final String? currentPeriodEnd;
  final int maxCustomLists;
  final int heatmapDays;
  final int monthlyStreakFreezes;

  const Entitlements({
    this.planId = 'free',
    this.status = 'active',
    this.provider = 'none',
    this.isPro = false,
    this.autoRenew = false,
    this.currentPeriodEnd,
    this.maxCustomLists = 4,
    this.heatmapDays = 28,
    this.monthlyStreakFreezes = 1,
  });

  factory Entitlements.fromJson(Map<String, dynamic> j) {
    final limits = Map<String, dynamic>.from(j['limits'] as Map? ?? {});
    final isPro = j['isPro'] as bool? ?? false;
    return Entitlements(
      planId: j['planId'] as String? ?? 'free',
      status: j['status'] as String? ?? 'active',
      provider: j['provider'] as String? ?? 'none',
      isPro: isPro,
      autoRenew: j['autoRenew'] as bool? ?? false,
      currentPeriodEnd: j['currentPeriodEnd'] as String?,
      maxCustomLists:
          (limits['maxCustomLists'] as num?)?.toInt() ?? (isPro ? 999 : 4),
      heatmapDays:
          (limits['heatmapDays'] as num?)?.toInt() ?? (isPro ? 112 : 28),
      monthlyStreakFreezes:
          (limits['monthlyStreakFreezes'] as num?)?.toInt() ?? (isPro ? 3 : 1),
    );
  }
}

class ParsedQuickAdd {
  final String title;
  final String? priority;
  final String? dueDate;
  final String? dueTime;
  final String? listId;
  final String recurrence;
  final bool important;
  final List<String> chips;

  const ParsedQuickAdd({
    required this.title,
    this.priority,
    this.dueDate,
    this.dueTime,
    this.listId,
    this.recurrence = 'none',
    this.important = false,
    this.chips = const [],
  });
}

String toDateKey(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String todayDateKey() => toDateKey(DateTime.now());

String offsetDateKey(int days) {
  final now = DateTime.now();
  return toDateKey(DateTime(now.year, now.month, now.day + days));
}

String formatDueLabel(String? key, String? time) {
  if (key == null || key.isEmpty) return '';
  String label;
  if (key == todayDateKey()) {
    label = 'Today';
  } else if (key == offsetDateKey(1)) {
    label = 'Tomorrow';
  } else if (key == offsetDateKey(-1)) {
    label = 'Yesterday';
  } else {
    final parts = key.split('-');
    if (parts.length == 3) {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      final m = int.tryParse(parts[1]) ?? 1;
      final d = int.tryParse(parts[2]) ?? 1;
      label = '${months[(m - 1).clamp(0, 11)]} $d';
    } else {
      label = key;
    }
  }
  if (time != null && time.length == 5) {
    final tp = time.split(':');
    final h = int.tryParse(tp[0]) ?? 9;
    final m = int.tryParse(tp[1]) ?? 0;
    final suffix = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final mm = m == 0 ? '' : ':${m.toString().padLeft(2, '0')}';
    label = '$label · $h12$mm $suffix';
  }
  return label;
}
