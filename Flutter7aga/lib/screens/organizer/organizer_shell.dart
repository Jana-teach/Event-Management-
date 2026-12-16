import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../shared/profile_screen.dart';
import 'create_edit_event_screen.dart';
import 'organizer_dashboard_screen.dart';
import 'organizer_events_screen.dart';

class OrganizerShell extends StatefulWidget {
  const OrganizerShell({super.key});

  @override
  State<OrganizerShell> createState() => _OrganizerShellState();
}

class _OrganizerShellState extends State<OrganizerShell> {
  int _index = 0;

  void _selectTab(int target) {
    setState(() => _index = target);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      OrganizerDashboardScreen(
        onGoToCreateEvent: () => _selectTab(2),
        onGoToMyEvents: () => _selectTab(1),
      ),
      OrganizerEventsScreen(
        onGoToCreateEvent: () => _selectTab(2),
      ),
      CreateEditEventScreen(
        onEventSaved: () => _selectTab(1),
      ),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.event_note_outlined),
              selectedIcon: Icon(Icons.event_note_rounded),
              label: 'My Events',
            ),
            NavigationDestination(
              icon: Icon(Icons.add_box_outlined),
              selectedIcon: Icon(Icons.add_box_rounded),
              label: 'Create Event',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
