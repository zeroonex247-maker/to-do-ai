import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../services/quick_add_parser.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class TasksTab extends StatefulWidget {
  final AppController controller;
  const TasksTab({super.key, required this.controller});

  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  final _quickCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  bool _showSearch = false;

  @override
  void dispose() {
    _quickCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _submitQuickAdd() {
    final text = _quickCtrl.text.trim();
    if (text.isEmpty) return;
    widget.controller.quickAddTask(text);
    _quickCtrl.clear();
    setState(() {});
  }

  String _viewTitle(AppController c) {
    return switch (c.activeView) {
      'today' => 'Today',
      'upcoming' => 'Upcoming',
      'important' => 'Important',
      'completed' => 'Completed',
      'all' => 'All Tasks',
      _ => c.activeView.startsWith('list:')
          ? c.lists
                  .where((l) => l.id == c.activeView.substring(5))
                  .firstOrNull
                  ?.name ??
              'List'
          : 'Tasks',
    };
  }

  void _showNewListDialog() {
    final nameCtrl = TextEditingController();
    const colors = ['#C84B31', '#3A7D5C', '#B7791F', '#3B6E8C', '#8C5A4A'];
    var selected = colors.first;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('New Custom List'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'e.g. Fitness'),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: colors.map((hex) {
                  final active = hex == selected;
                  return GestureDetector(
                    onTap: () => setModalState(() => selected = hex),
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
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final ok = await widget.controller
                    .createList(nameCtrl.text.trim(), selected);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                if (!ok && widget.controller.errorMessage != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(widget.controller.errorMessage!),
                      action: SnackBarAction(
                        label: 'Upgrade',
                        onPressed: () => widget.controller.setTab(3),
                      ),
                    ),
                  );
                  widget.controller.clearError();
                }
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  void _openTaskDetails(TaskItem task) {
    final c = widget.controller;
    final titleCtrl = TextEditingController(text: task.title);
    final notesCtrl = TextEditingController(text: task.notes);
    final subCtrl = TextEditingController();
    var priority = task.priority;
    var important = task.important;
    var listId = task.listId;
    var recurrence = task.recurrence;
    var subtasks = List<Subtask>.from(task.subtasks);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final p = ctx.palette;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        'Task Details',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: p.inkPrimary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => setSheet(() => important = !important),
                        icon: Icon(
                          important
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: important ? p.star : p.inkSecondary,
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          c.deleteTask(task);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Task deleted'),
                              action: SnackBarAction(
                                label: 'Undo',
                                onPressed: c.undoDelete,
                              ),
                            ),
                          );
                        },
                        icon: Icon(Icons.delete_outline_rounded, color: p.danger),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['high', 'medium', 'low'].map((pr) {
                      final active = priority == pr;
                      return ChoiceChip(
                        label: Text(pr.toUpperCase()),
                        selected: active,
                        onSelected: (_) => setSheet(() => priority = pr),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: c.lists.any((l) => l.id == listId)
                              ? listId
                              : (c.lists.isNotEmpty ? c.lists.first.id : null),
                          decoration: const InputDecoration(labelText: 'List'),
                          items: c.lists
                              .map((l) => DropdownMenuItem(
                                    value: l.id,
                                    child: Text(l.name),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheet(() => listId = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: recurrence,
                          decoration:
                              const InputDecoration(labelText: 'Repeat'),
                          items: const [
                            DropdownMenuItem(value: 'none', child: Text('Once')),
                            DropdownMenuItem(
                                value: 'daily', child: Text('Daily')),
                            DropdownMenuItem(
                                value: 'weekdays', child: Text('Weekdays')),
                            DropdownMenuItem(
                                value: 'weekly', child: Text('Weekly')),
                          ],
                          onChanged: (v) {
                            if (v != null) setSheet(() => recurrence = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Subtasks (${subtasks.where((s) => s.completed).length}/${subtasks.length})',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: p.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...subtasks.asMap().entries.map((entry) {
                    final s = entry.value;
                    return CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: s.completed,
                      title: Text(
                        s.title,
                        style: TextStyle(
                          decoration:
                              s.completed ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      secondary: IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () =>
                            setSheet(() => subtasks.removeAt(entry.key)),
                      ),
                      onChanged: (v) {
                        setSheet(() {
                          subtasks[entry.key] =
                              s.copyWith(completed: v ?? false);
                        });
                      },
                    );
                  }),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: subCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Add a subtask...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        onPressed: () {
                          final t = subCtrl.text.trim();
                          if (t.isEmpty) return;
                          setSheet(() {
                            subtasks.add(Subtask(
                              id: 'st_${DateTime.now().microsecondsSinceEpoch}',
                              title: t,
                            ));
                            subCtrl.clear();
                          });
                        },
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      c.updateTask(task.copyWith(
                        title: titleCtrl.text.trim().isEmpty
                            ? task.title
                            : titleCtrl.text.trim(),
                        notes: notesCtrl.text,
                        priority: priority,
                        important: important,
                        listId: listId,
                        recurrence: recurrence,
                        subtasks: subtasks,
                      ));
                      Navigator.pop(ctx);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = context.palette;
    final parsed = _quickCtrl.text.isEmpty
        ? null
        : QuickAddParser.parse(_quickCtrl.text, c.lists);
    final items = c.filteredTasks;
    final todayTasks = c.tasks.where((t) => t.dueDate == todayDateKey());
    final doneToday = todayTasks.where((t) => t.completed).length;
    final progress =
        todayTasks.isEmpty ? 0.0 : doneToday / todayTasks.length;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _viewTitle(c),
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: p.inkPrimary,
                                letterSpacing: -0.7,
                              ),
                            ),
                            Text(
                              '$doneToday of ${todayTasks.length} today · ${c.consistency.weeklyConsistencyPct}% weekly consistency',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Streak Pill
                      InkWell(
                        onTap: () => c.setTab(1),
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: p.accentSoft,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.local_fire_department_rounded,
                                  color: p.accent, size: 17),
                              const SizedBox(width: 4),
                              Text(
                                '${c.consistency.currentStreak}d',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ProgressRing(
                        progress: progress,
                        size: 40,
                        strokeWidth: 4,
                        child: Text(
                          '${(progress * 100).round()}%',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: p.inkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Smart Quick-Add Bar
                  EditorialCard(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.auto_awesome_rounded,
                                color: p.accent, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _quickCtrl,
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) => _submitQuickAdd(),
                                decoration: InputDecoration(
                                  hintText:
                                      'Try: Ship v1 !high #work tomorrow 4pm',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  isDense: true,
                                  contentPadding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  hintStyle: TextStyle(
                                    color: p.inkTertiary,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ),
                            IconButton.filled(
                              onPressed: _submitQuickAdd,
                              style: IconButton.styleFrom(
                                backgroundColor: p.accent,
                                foregroundColor: p.onAccent,
                              ),
                              icon: const Icon(Icons.add_rounded, size: 20),
                            ),
                          ],
                        ),
                        if (parsed != null && parsed.chips.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: parsed.chips
                                .map((chip) => Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: p.accentSoft,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        chip,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: p.accent,
                                        ),
                                      ),
                                    ))
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Smart views & lists horizontal strip
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _ViewChip(
                          label: 'Today',
                          count: c.countForView('today'),
                          selected: c.activeView == 'today',
                          onTap: () => c.setView('today'),
                        ),
                        _ViewChip(
                          label: 'Upcoming',
                          count: c.countForView('upcoming'),
                          selected: c.activeView == 'upcoming',
                          onTap: () => c.setView('upcoming'),
                        ),
                        _ViewChip(
                          label: 'Important',
                          count: c.countForView('important'),
                          selected: c.activeView == 'important',
                          onTap: () => c.setView('important'),
                        ),
                        _ViewChip(
                          label: 'All',
                          count: c.countForView('all'),
                          selected: c.activeView == 'all',
                          onTap: () => c.setView('all'),
                        ),
                        _ViewChip(
                          label: 'Done',
                          count: c.countForView('completed'),
                          selected: c.activeView == 'completed',
                          onTap: () => c.setView('completed'),
                        ),
                        const SizedBox(width: 4),
                        ...c.lists.map((l) => _ViewChip(
                              label: l.name,
                              dotColor: parseHexColor(l.color),
                              selected: c.activeView == 'list:${l.id}',
                              onTap: () => c.setView('list:${l.id}'),
                            )),
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 15),
                          label: const Text('List'),
                          onPressed: _showNewListDialog,
                          backgroundColor: p.surfaceSubtle,
                          side: BorderSide(color: p.borderSubtle),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Search + Sort Row
                  Row(
                    children: [
                      if (_showSearch)
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            autofocus: true,
                            onChanged: c.setSearchQuery,
                            decoration: InputDecoration(
                              hintText: 'Search tasks...',
                              isDense: true,
                              prefixIcon: const Icon(Icons.search, size: 18),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.close, size: 16),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  c.setSearchQuery('');
                                  setState(() => _showSearch = false);
                                },
                              ),
                            ),
                          ),
                        )
                      else ...[
                        ...['all', 'active', 'done'].map((s) {
                          final active = c.statusFilter == s;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                s[0].toUpperCase() + s.substring(1),
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: active,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => c.setStatusFilter(s),
                            ),
                          );
                        }),
                        const Spacer(),
                        IconButton(
                          onPressed: () => setState(() => _showSearch = true),
                          icon: const Icon(Icons.search_rounded, size: 20),
                        ),
                      ],
                      PopupMenuButton<String>(
                        initialValue: c.sortBy,
                        icon: const Icon(Icons.sort_rounded, size: 20),
                        onSelected: c.setSortBy,
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'manual', child: Text('Manual Order')),
                          PopupMenuItem(
                              value: 'priority', child: Text('Priority')),
                          PopupMenuItem(value: 'due', child: Text('Due Date')),
                          PopupMenuItem(value: 'alpha', child: Text('A – Z')),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.all(24),
              sliver: SliverToBoxAdapter(
                child: EditorialCard(
                  color: p.surfaceSubtle,
                  padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                  child: Column(
                    children: [
                      Icon(Icons.spa_outlined, size: 36, color: p.low),
                      const SizedBox(height: 10),
                      Text(
                        'All clear here',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: p.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Type above with !high, #work, tomorrow, or 4pm to add a smart task.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.inkSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 9),
                itemBuilder: (context, idx) {
                  final task = items[idx];
                  final list = c.lists
                      .where((l) => l.id == task.listId)
                      .firstOrNull;
                  final prioColor = switch (task.priority) {
                    'high' => p.high,
                    'low' => p.low,
                    _ => p.medium,
                  };
                  final subDone =
                      task.subtasks.where((s) => s.completed).length;

                  return Dismissible(
                    key: ValueKey(task.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      decoration: BoxDecoration(
                        color: p.danger,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child:
                          const Icon(Icons.delete_rounded, color: Colors.white),
                    ),
                    onDismissed: (_) {
                      c.deleteTask(task);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Task deleted'),
                          action: SnackBarAction(
                            label: 'Undo',
                            onPressed: c.undoDelete,
                          ),
                        ),
                      );
                    },
                    child: EditorialCard(
                      onTap: () => _openTaskDetails(task),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 11),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: () => c.toggleTaskCompleted(task),
                            child: Container(
                              margin: const EdgeInsets.only(top: 2),
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: task.completed
                                    ? p.low
                                    : Colors.transparent,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: task.completed ? p.low : prioColor,
                                  width: 2,
                                ),
                              ),
                              child: task.completed
                                  ? const Icon(Icons.check_rounded,
                                      size: 15, color: Colors.white)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: task.completed
                                        ? p.inkTertiary
                                        : p.inkPrimary,
                                    decoration: task.completed
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (task.dueDate != null)
                                      _MetaTag(
                                        icon: Icons.schedule_rounded,
                                        label: formatDueLabel(
                                            task.dueDate, task.dueTime),
                                        color: p.inkSecondary,
                                      ),
                                    if (list != null)
                                      _MetaTag(
                                        dotColor: parseHexColor(list.color),
                                        label: list.name,
                                        color: p.inkSecondary,
                                      ),
                                    if (task.recurrence != 'none')
                                      _MetaTag(
                                        icon: Icons.repeat_rounded,
                                        label: task.recurrence,
                                        color: p.low,
                                      ),
                                    if (task.subtasks.isNotEmpty)
                                      _MetaTag(
                                        icon: Icons.checklist_rounded,
                                        label:
                                            '$subDone/${task.subtasks.length}',
                                        color: p.inkSecondary,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => c.updateTask(
                              task.copyWith(important: !task.important),
                            ),
                            icon: Icon(
                              task.important
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 20,
                              color: task.important ? p.star : p.inkTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ViewChip extends StatelessWidget {
  final String label;
  final int? count;
  final Color? dotColor;
  final bool selected;
  final VoidCallback onTap;

  const _ViewChip({
    required this.label,
    this.count,
    this.dotColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: p.accent,
        backgroundColor: p.surface,
        side: BorderSide(color: selected ? p.accent : p.borderSubtle),
        showCheckmark: false,
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? p.onAccent : p.inkPrimary,
              ),
            ),
            if (count != null && count! > 0) ...[
              const SizedBox(width: 5),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  color: selected
                      ? p.onAccent.withValues(alpha: 0.85)
                      : p.inkTertiary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  final IconData? icon;
  final Color? dotColor;
  final String label;
  final Color color;

  const _MetaTag({
    this.icon,
    this.dotColor,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
        ],
        if (dotColor != null) ...[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
