import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../state/controller_scope.dart';
import '../../widgets/upcoming_event_tile.dart';
import '../shared/event_detail_screen.dart';

class UserUpcomingScreen extends StatefulWidget {
  const UserUpcomingScreen({super.key});

  @override
  State<UserUpcomingScreen> createState() => _UserUpcomingScreenState();
}

class _UserUpcomingScreenState extends State<UserUpcomingScreen> {
  DateTime? _selectedDate;

  String _monthName(int month) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return names[month - 1];
  }

  String _weekdayShort(int weekday) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[weekday - 1];
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final controller = ControllerScope.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final upcomingEvents = controller.allEvents
        .where((e) => !e.date.isBefore(today))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final uniqueDates = <DateTime>[];
    for (final e in upcomingEvents) {
      if (!uniqueDates.any((d) => _sameDay(d, e.date))) {
        uniqueDates.add(e.date);
      }
    }

    final filtered = _selectedDate == null
        ? upcomingEvents
        : upcomingEvents.where((e) => _sameDay(e.date, _selectedDate!)).toList();

    final activeMonth = _selectedDate != null
        ? _monthName(_selectedDate!.month)
        : (uniqueDates.isNotEmpty
            ? _monthName(uniqueDates.first.month)
            : _monthName(today.month));

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.primaryBlue,
        backgroundColor: AppColors.card,
        onRefresh: controller.refreshEvents,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Upcoming Events',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedDate = null),
                  child: Text(
                    _selectedDate == null ? 'All Dates' : 'Show All',
                    style: const TextStyle(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              activeMonth,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            if (uniqueDates.isNotEmpty)
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: uniqueDates.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final date = uniqueDates[index];
                    final isSelected =
                        _selectedDate != null && _sameDay(_selectedDate!, date);
                    return InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        setState(() {
                          _selectedDate = isSelected ? null : date;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 56,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryBlue
                              : AppColors.card,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primaryBlue
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              date.day.toString().padLeft(2, '0'),
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _weekdayShort(date.weekday),
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.88)
                                    : AppColors.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 20),
            if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Text(
                    'No upcoming events scheduled for this date.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              )
            else
              for (int i = 0; i < filtered.length; i++) ...[
                UpcomingEventTile(
                  event: filtered[i],
                  highlighted: i == 0,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            EventDetailScreen(eventId: filtered[i].id),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}
