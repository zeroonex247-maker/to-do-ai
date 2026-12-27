import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class ConsistencyTab extends StatefulWidget {
  final AppController controller;
  const ConsistencyTab({super.key, required this.controller});

  @override
  State<ConsistencyTab> createState() => _ConsistencyTabState();
}

class _ConsistencyTabState extends State<ConsistencyTab> {
  HeatmapDay? _selectedDay;

  void _showAddHabitDialog() {
    final ctrl = TextEditingController();
    const colors = ['#3A7D5C', '#C84B31', '#3B6E8C', '#B7791F'];
    var selectedColor = colors.first;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: const Text('New Daily Habit'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                decoration:
                    const InputDecoration(hintText: 'e.g. Write 200 words'),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: colors.map((hex) {
                  final active = selectedColor == hex;
                  return GestureDetector(
                    onTap: () => setModal(() => selectedColor = hex),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: parseHexColor(hex),
                        shape: BoxShape.circle,
                        border: active
                            ? Border.all(
                                color: Theme.of(ctx).colorScheme.onSurface,
                                width: 2.5,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (ctrl.text.trim().isNotEmpty) {
                  widget.controller.addHabit(ctrl.text.trim(), selectedColor);
                }
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.consistency;
    final p = context.palette;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Text(
            'Consistency',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: p.inkPrimary,
              letterSpacing: -0.7,
            ),
          ),
          Text(
            'Show up daily — protect streaks with freeze shields.',
            style: TextStyle(fontSize: 13, color: p.inkSecondary),
          ),
          const SizedBox(height: 16),

          // Streak Hero Card
          EditorialCard(
            color: p.inkPrimary,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: p.accent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.local_fire_department_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s.currentStreak} Day Streak',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          Text(
                            'Best: ${s.longestStreak} days · ${s.weeklyConsistencyPct}% this week',
                            style: const TextStyle(
                              color: Color(0xCCFFFFFF),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStat(
                        label: 'Today',
                        value: '${s.completedToday}/${s.dailyGoal}',
                      ),
                    ),
                    Expanded(
                      child: _HeroStat(
                        label: 'Focus',
                        value: '${s.totalFocusMinutes}m',
                      ),
                    ),
                    Expanded(
                      child: _HeroStat(
                        label: 'Best Day',
                        value: s.bestDay ?? '—',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: s.todayFrozen
                        ? null
                        : () async {
                            final ok = await c.useStreakFreeze();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? 'Streak freeze activated for today ❄'
                                      : (c.errorMessage ?? 'Cannot freeze'),
                                ),
                              ),
                            );
                            c.clearError();
                          },
                    icon: const Icon(Icons.ac_unit_rounded, size: 17),
                    label: Text(
                      s.todayFrozen
                          ? 'Today Protected by Freeze'
                          : 'Use Streak Freeze (${s.freezesRemaining}/${s.freezesAllowed} left)',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0x55FFFFFF)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Contribution Heatmap
          EditorialCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Consistency Heatmap',
                  subtitle: c.isPro
                      ? '16-week full history (Pro unlocked)'
                      : '4-week view · Upgrade for 16 weeks',
                  trailing: !c.isPro
                      ? TextButton(
                          onPressed: () => c.setTab(3),
                          child: Text(
                            'Unlock',
                            style: TextStyle(
                                color: p.accent, fontWeight: FontWeight.w700),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 14),
                HeatmapGrid(
                  days: s.heatmap,
                  onSelect: (day) => setState(() => _selectedDay = day),
                ),
                const SizedBox(height: 10),
                if (_selectedDay != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.borderSubtle),
                    ),
                    child: Text(
                      _selectedDay!.frozen
                          ? '${_selectedDay!.dateKey} · Protected by Streak Freeze ❄'
                          : '${_selectedDay!.dateKey} · ${_selectedDay!.tasks} tasks, ${_selectedDay!.habits} habits, ${_selectedDay!.focusMinutes}m focus',
                      style: TextStyle(fontSize: 12, color: p.inkPrimary),
                    ),
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('Less',
                          style: TextStyle(fontSize: 11, color: p.inkTertiary)),
                      const SizedBox(width: 5),
                      for (final col in [p.heat0, p.heat1, p.heat2, p.heat3, p.heat4])
                        Container(
                          margin: const EdgeInsets.only(right: 3),
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: col,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      const SizedBox(width: 2),
                      Text('More',
                          style: TextStyle(fontSize: 11, color: p.inkTertiary)),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Weekly Bar Chart
          EditorialCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Last 7 Days',
                  subtitle:
                      '${s.consistentDaysLast7}/7 active days · Target ${s.dailyGoal}/day',
                ),
                const SizedBox(height: 14),
                WeeklyBarChart(bars: s.weeklyBars, dailyGoal: s.dailyGoal),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Recurring Habits Tracker
          SectionHeader(
            title: 'Daily Habits',
            subtitle: 'Tap to check in and build compounding streaks',
            trailing: FilledButton.tonalIcon(
              onPressed: _showAddHabitDialog,
              icon: const Icon(Icons.add, size: 17),
              label: const Text('Add'),
            ),
          ),
          const SizedBox(height: 10),
          ...c.habits.map((h) {
            final col = parseHexColor(h.color);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: EditorialCard(
                onTap: () => c.toggleHabit(h),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: h.completedToday ? col : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: col, width: 2),
                      ),
                      child: h.completedToday
                          ? const Icon(Icons.check_rounded,
                              size: 18, color: Colors.white)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            h.title,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: p.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: h.last7
                                .map((d) => Container(
                                      margin: const EdgeInsets.only(right: 4),
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: d.done ? col : p.heat0,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ))
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: col.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '🔥 ${h.streak}d',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: col,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  const _HeroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xAAFFFFFF), fontSize: 11.5),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
