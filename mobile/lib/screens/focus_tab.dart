import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class FocusTab extends StatefulWidget {
  final AppController controller;
  const FocusTab({super.key, required this.controller});

  @override
  State<FocusTab> createState() => _FocusTabState();
}

class _FocusTabState extends State<FocusTab> {
  static const _presets = [15, 25, 45, 5];
  int _selectedMinutes = 25;
  int _remainingSeconds = 25 * 60;
  bool _running = false;
  Timer? _timer;
  String? _selectedTaskId;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _selectPreset(int mins) {
    _timer?.cancel();
    setState(() {
      _running = false;
      _selectedMinutes = mins;
      _remainingSeconds = mins * 60;
    });
  }

  void _toggleTimer() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remainingSeconds <= 1) {
        t.cancel();
        _completeSession();
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  Future<void> _completeSession() async {
    _timer?.cancel();
    setState(() {
      _running = false;
      _remainingSeconds = _selectedMinutes * 60;
    });
    await widget.controller.logFocusSession(
      _selectedMinutes,
      taskId: _selectedTaskId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Logged ${_selectedMinutes}m focus session to your consistency log!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = context.palette;
    final totalSecs = _selectedMinutes * 60;
    final progress = totalSecs == 0 ? 0.0 : 1 - (_remainingSeconds / totalSecs);
    final mm = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_remainingSeconds % 60).toString().padLeft(2, '0');
    final activeTasks = c.tasks.where((t) => !t.completed).toList();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Text(
            'Focus',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: p.inkPrimary,
              letterSpacing: -0.7,
            ),
          ),
          Text(
            'Deep work timer — every session strengthens your heatmap.',
            style: TextStyle(fontSize: 13, color: p.inkSecondary),
          ),
          const SizedBox(height: 18),

          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: _presets.map((m) {
              final active = _selectedMinutes == m;
              return ChoiceChip(
                label: Text(m == 5 ? '5m Break' : '${m}m Focus'),
                selected: active,
                onSelected: (_) => _selectPreset(m),
                selectedColor: p.accent,
                labelStyle: TextStyle(
                  color: active ? p.onAccent : p.inkPrimary,
                  fontWeight: FontWeight.w600,
                ),
                showCheckmark: false,
              );
            }).toList(),
          ),
          const SizedBox(height: 24),

          Center(
            child: ProgressRing(
              progress: progress,
              size: 224,
              strokeWidth: 11,
              activeColor: _selectedMinutes == 5 ? p.low : p.accent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$mm:$ss',
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w800,
                      color: p.inkPrimary,
                      letterSpacing: -1.5,
                    ),
                  ),
                  Text(
                    _running
                        ? (_selectedMinutes == 5 ? 'Resting' : 'Deep focus')
                        : 'Ready to begin',
                    style: TextStyle(color: p.inkSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => _selectPreset(_selectedMinutes),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Reset'),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _toggleTimer,
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                ),
                icon: Icon(
                  _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
                label: Text(_running ? 'Pause' : 'Start'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _completeSession,
              child: Text(
                'Complete & log ${_selectedMinutes}m now',
                style: TextStyle(color: p.low, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 18),

          EditorialCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Link to active task',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: p.inkPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue:
                      activeTasks.any((t) => t.id == _selectedTaskId)
                          ? _selectedTaskId
                          : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    hintText: 'Choose a task (optional)',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('General deep work'),
                    ),
                    ...activeTasks.map(
                      (t) => DropdownMenuItem<String?>(
                        value: t.id,
                        child: Text(t.title, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _selectedTaskId = v),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.timelapse_rounded, size: 17, color: p.low),
                    const SizedBox(width: 6),
                    Text(
                      'Total logged focus: ${c.consistency.totalFocusMinutes} minutes',
                      style: TextStyle(
                        fontSize: 13,
                        color: p.inkSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
