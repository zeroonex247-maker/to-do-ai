import '../models/models.dart';

class QuickAddParser {
  static const Map<String, int> _weekdays = {
    'monday': DateTime.monday,
    'mon': DateTime.monday,
    'tuesday': DateTime.tuesday,
    'tue': DateTime.tuesday,
    'tues': DateTime.tuesday,
    'wednesday': DateTime.wednesday,
    'wed': DateTime.wednesday,
    'thursday': DateTime.thursday,
    'thu': DateTime.thursday,
    'thurs': DateTime.thursday,
    'friday': DateTime.friday,
    'fri': DateTime.friday,
    'saturday': DateTime.saturday,
    'sat': DateTime.saturday,
    'sunday': DateTime.sunday,
    'sun': DateTime.sunday,
  };

  static String _nextWeekday(int targetWeekday) {
    final now = DateTime.now();
    var diff = (targetWeekday - now.weekday + 7) % 7;
    if (diff == 0) diff = 7;
    return toDateKey(DateTime(now.year, now.month, now.day + diff));
  }

  static ParsedQuickAdd parse(String raw, List<TaskList> lists) {
    var text = raw;
    String? priority;
    String? dueDate;
    String? dueTime;
    String? listId;
    var recurrence = 'none';
    var important = false;
    final chips = <String>[];

    // Priority: !high, !med, !medium, !low, !p1, !p2, !p3
    text = text.replaceAllMapped(
      RegExp(r'(?:^|\s)!(high|med|medium|low|p1|p2|p3)(?=\s|$)',
          caseSensitive: false),
      (m) {
        final t = m.group(1)!.toLowerCase();
        if (t == 'high' || t == 'p1') {
          priority = 'high';
        } else if (t == 'med' || t == 'medium' || t == 'p2') {
          priority = 'medium';
        } else {
          priority = 'low';
        }
        chips.add('Priority: $priority');
        return ' ';
      },
    );

    // Important marker
    text = text.replaceAllMapped(
      RegExp(r'(?:^|\s)(!important|!star)(?=\s|$)', caseSensitive: false),
      (_) {
        important = true;
        chips.add('Starred');
        return ' ';
      },
    );

    // Recurrence: daily, weekdays, weekly, every day
    text = text.replaceAllMapped(
      RegExp(r'(?:^|\s)(every\s+day|daily|weekdays|weekly)(?=\s|$)',
          caseSensitive: false),
      (m) {
        final p = m.group(1)!.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        if (p == 'every day' || p == 'daily') {
          recurrence = 'daily';
          chips.add('Repeats: Daily');
        } else if (p == 'weekdays') {
          recurrence = 'weekdays';
          chips.add('Repeats: Weekdays');
        } else {
          recurrence = 'weekly';
          chips.add('Repeats: Weekly');
        }
        return ' ';
      },
    );

    // List tag: #work, #personal, etc.
    text = text.replaceAllMapped(
      RegExp(r'(?:^|\s)#([a-z0-9_-]+)(?=\s|$)', caseSensitive: false),
      (m) {
        final name = m.group(1)!.toLowerCase();
        for (final l in lists) {
          if (l.name.toLowerCase() == name || l.id.toLowerCase() == name) {
            listId = l.id;
            chips.add('#${l.name}');
            return ' ';
          }
        }
        return m.group(0)!;
      },
    );

    // Relative dates
    text = text.replaceAllMapped(
      RegExp(r'(?:^|\s)(next\s+week|tomorrow|tmr|today|tod)(?=\s|$)',
          caseSensitive: false),
      (m) {
        final p = m.group(1)!.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        if (p == 'today' || p == 'tod') {
          dueDate = todayDateKey();
          chips.add('Today');
        } else if (p == 'tomorrow' || p == 'tmr') {
          dueDate = offsetDateKey(1);
          chips.add('Tomorrow');
        } else {
          dueDate = offsetDateKey(7);
          chips.add('Next week');
        }
        return ' ';
      },
    );

    // Weekdays
    if (dueDate == null) {
      text = text.replaceAllMapped(
        RegExp(
          r'(?:^|\s)(?:on\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|tues|wed|thu|thurs|fri|sat|sun)(?=\s|$)',
          caseSensitive: false,
        ),
        (m) {
          final day = _weekdays[m.group(1)!.toLowerCase()];
          if (day != null) {
            dueDate = _nextWeekday(day);
            chips.add(formatDueLabel(dueDate, null));
            return ' ';
          }
          return m.group(0)!;
        },
      );
    }

    // Time: 4pm, 9:30am
    text = text.replaceAllMapped(
      RegExp(r'(?:^|\s)(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)(?=\s|$)',
          caseSensitive: false),
      (m) {
        var h = int.parse(m.group(1)!);
        final min = m.group(2) != null ? int.parse(m.group(2)!) : 0;
        if (h < 1 || h > 12 || min > 59) return m.group(0)!;
        final isPm = m.group(3)!.toLowerCase() == 'pm';
        if (isPm && h != 12) h += 12;
        if (!isPm && h == 12) h = 0;
        dueTime =
            '${h.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}';
        chips.add(formatDueLabel(dueDate ?? todayDateKey(), dueTime)
            .split('·')
            .last
            .trim());
        return ' ';
      },
    );

    // 24h time: 14:30
    if (dueTime == null) {
      text = text.replaceAllMapped(
        RegExp(r'(?:^|\s)(?:at\s+)?([01]?\d|2[0-3]):([0-5]\d)(?=\s|$)'),
        (m) {
          final h = int.parse(m.group(1)!);
          final min = m.group(2)!;
          dueTime = '${h.toString().padLeft(2, '0')}:$min';
          chips.add(dueTime!);
          return ' ';
        },
      );
    }

    return ParsedQuickAdd(
      title: text.replaceAll(RegExp(r'\s{2,}'), ' ').trim(),
      priority: priority,
      dueDate: dueDate,
      dueTime: dueTime,
      listId: listId,
      recurrence: recurrence,
      important: important,
      chips: chips,
    );
  }
}
