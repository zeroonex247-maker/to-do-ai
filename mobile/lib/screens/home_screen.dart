import 'package:material_ui/material_ui.dart';
import '../state/app_controller.dart';
import 'account_tab.dart';
import 'consistency_tab.dart';
import 'focus_tab.dart';
import 'pro_paywall_tab.dart';
import 'tasks_tab.dart';

class HomeScreen extends StatelessWidget {
  final AppController controller;
  const HomeScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final tabs = [
          TasksTab(controller: controller),
          ConsistencyTab(controller: controller),
          FocusTab(controller: controller),
          ProPaywallTab(controller: controller),
          AccountTab(controller: controller),
        ];

        return Scaffold(
          body: IndexedStack(
            index: controller.currentTab,
            children: tabs,
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: controller.currentTab,
            onDestinationSelected: controller.setTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.check_circle_outline_rounded),
                selectedIcon: Icon(Icons.check_circle_rounded),
                label: 'Tasks',
              ),
              NavigationDestination(
                icon: Icon(Icons.local_fire_department_outlined),
                selectedIcon: Icon(Icons.local_fire_department_rounded),
                label: 'Streak',
              ),
              NavigationDestination(
                icon: Icon(Icons.timer_outlined),
                selectedIcon: Icon(Icons.timer_rounded),
                label: 'Focus',
              ),
              NavigationDestination(
                icon: Icon(Icons.workspace_premium_outlined),
                selectedIcon: Icon(Icons.workspace_premium_rounded),
                label: 'Pro',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Account',
              ),
            ],
          ),
        );
      },
    );
  }
}
