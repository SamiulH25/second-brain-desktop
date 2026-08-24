import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/dashboard/dashboard_screen.dart';
import '../features/notes/notes_screen.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/calendar/calendar_repository.dart';
import '../features/tasks/tasks_providers.dart' show tasksListProvider;
import '../features/tasks/tasks_screen.dart';

/// App shell: bottom NavigationBar with four tabs whose bodies stay alive in
/// an IndexedStack so scroll positions and streams survive tab switches.
/// Detail screens are pushed with plain Navigator routes (no router package
/// in v1).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;

  static const _screens = [
    DashboardScreen(),
    CalendarScreen(),
    TasksScreen(),
    NotesScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // Plan Phase 4.4: one background calendar pull per app launch.
    ref.read(calendarRepositoryProvider).syncOncePerLaunch();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksListProvider).valueOrNull ?? const [];
    final now = DateTime.now();
    final todayStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).millisecondsSinceEpoch;
    final overdueCount = tasks
        .where(
          (t) =>
              t.completedAt == null && t.dueAt != null && t.dueAt! < todayStart,
        )
        .length;

    return Scaffold(
      body: IndexedStack(index: _tab, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Today',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: overdueCount > 0
                ? Badge(
                    label: Text('$overdueCount'),
                    child: const Icon(Icons.check_circle_outline),
                  )
                : const Icon(Icons.check_circle_outline),
            selectedIcon: overdueCount > 0
                ? Badge(
                    label: Text('$overdueCount'),
                    child: const Icon(Icons.check_circle),
                  )
                : const Icon(Icons.check_circle),
            label: 'Tasks',
          ),
          const NavigationDestination(
            icon: Icon(Icons.notes_outlined),
            selectedIcon: Icon(Icons.notes),
            label: 'Notes',
          ),
        ],
      ),
    );
  }
}
