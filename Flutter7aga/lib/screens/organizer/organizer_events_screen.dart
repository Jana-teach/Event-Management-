import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../state/controller_scope.dart';
import '../../widgets/managed_event_card.dart';

class OrganizerEventsScreen extends StatefulWidget {
  const OrganizerEventsScreen({
    super.key,
    required this.onGoToCreateEvent,
  });

  final VoidCallback onGoToCreateEvent;

  @override
  State<OrganizerEventsScreen> createState() => _OrganizerEventsScreenState();
}

class _OrganizerEventsScreenState extends State<OrganizerEventsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ControllerScope.of(context);
    final query = _searchController.text.trim().toLowerCase();
    final events = controller.myManagedEvents.where((e) {
      if (query.isEmpty) return true;
      return '${e.title} ${e.place} ${e.address} ${e.category} ${e.details}'
          .toLowerCase()
          .contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Events'),
        actions: [
          IconButton(
            tooltip: 'Create Event',
            onPressed: widget.onGoToCreateEvent,
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.primaryBlue,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryBlue,
        backgroundColor: AppColors.card,
        onRefresh: controller.refreshEvents,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Filter my events...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            if (controller.isEventsLoading && events.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primaryBlue),
                ),
              )
            else if (events.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 52),
                child: Column(
                  children: [
                    const Icon(
                      Icons.event_busy_outlined,
                      size: 46,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No events created by you yet.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: widget.onGoToCreateEvent,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Create Event'),
                    ),
                  ],
                ),
              )
            else
              for (final event in events) ManagedEventCard(event: event),
          ],
        ),
      ),
    );
  }
}
