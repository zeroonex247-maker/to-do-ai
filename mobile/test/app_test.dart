import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:todo_ai/main.dart';
import 'package:todo_ai/models/models.dart';
import 'package:todo_ai/services/quick_add_parser.dart';
import 'package:todo_ai/state/app_controller.dart';

void main() {
  test('QuickAddParser extracts priority, list, date, time, star, and recurrence', () {
    final now = DateTime.now().toIso8601String();
    final lists = [
      TaskList(id: 'work', name: 'Work', color: '#C84B31', updatedAt: now),
    ];
    final parsed = QuickAddParser.parse(
      'Ship Android build !high !star #work tomorrow 4:30pm daily',
      lists,
    );
    expect(parsed.title, 'Ship Android build');
    expect(parsed.priority, 'high');
    expect(parsed.important, true);
    expect(parsed.listId, 'work');
    expect(parsed.dueDate, offsetDateKey(1));
    expect(parsed.dueTime, '16:30');
    expect(parsed.recurrence, 'daily');
  });

  test('AppController demo flow supports task add, habit toggle, freeze, and Pro upgrade', () async {
    final c = AppController();
    c.enterOfflineDemo();
    expect(c.isAuthenticated, true);
    expect(c.isPro, false);
    expect(c.consistency.heatmap.length, 28);

    // Pro Sage theme locked on Free
    final sageBefore = await c.setTheme('sage');
    expect(sageBefore, false);

    // Quick add task
    final beforeCount = c.tasks.length;
    await c.quickAddTask('Review Play Console !high tomorrow');
    expect(c.tasks.length, beforeCount + 1);

    // Upgrade to Pro via sandbox billing
    final upgraded = await c.purchasePlan(BillingPlan.defaults[1]);
    expect(upgraded, true);
    expect(c.isPro, true);
    expect(c.consistency.heatmap.length, 112);

    // Pro Sage theme unlocked after upgrade
    final sageAfter = await c.setTheme('sage');
    expect(sageAfter, true);
    expect(c.themeKey, 'sage');
  });

  testWidgets('TodoAiApp toggles Light/Dark on intro and keeps preference into HomeScreen & Account settings', (tester) async {
    final c = AppController();
    await tester.pumpWidget(TodoAiApp(controller: c));
    expect(find.text('Welcome back'), findsOneWidget);
    expect(c.themeKey, 'light');

    // Switch to Dark on intro screen
    await tester.tap(find.byKey(const Key('intro_theme_toggle')));
    await tester.pumpAndSettle();
    expect(c.themeKey, 'dark');
    expect(find.text('Dark'), findsOneWidget);

    // Enter preview and confirm preference persists
    await tester.tap(find.text('Try Instant Preview (Offline)'));
    await tester.pumpAndSettle();
    expect(c.themeKey, 'dark');
    expect(find.text('Today'), findsWidgets);

    // Switch back to Paper Light from Account settings anytime
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paper Light'));
    await tester.pumpAndSettle();
    expect(c.themeKey, 'light');
  });
}
