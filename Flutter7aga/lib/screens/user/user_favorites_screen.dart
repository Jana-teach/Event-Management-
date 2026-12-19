import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_event.dart';
import '../../services/api_client.dart';
import '../../state/controller_scope.dart';
import '../../widgets/event_card.dart';
import '../shared/event_detail_screen.dart';

class UserFavoritesScreen extends StatefulWidget {
  const UserFavoritesScreen({
    super.key,
    this.initialShowBookings = false,
    this.showAppBar = false,
  });

  final bool initialShowBookings;
  final bool showAppBar;

  @override
  State<UserFavoritesScreen> createState() => _UserFavoritesScreenState();
}

class _UserFavoritesScreenState extends State<UserFavoritesScreen> {
  late bool _showBookings;

  @override
  void initState() {
    super.initState();
    _showBookings = widget.initialShowBookings;
  }

  Future<void> _cancelReservation(AppEvent event) async {
    final controller = ControllerScope.of(context);
    try {
      await controller.cancelBooking(event);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cancelled reservation for ${event.title}.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _toggleFavorite(AppEvent event) async {
    try {
      await ControllerScope.of(context).toggleFavorite(event);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ControllerScope.of(context);
    final items =
        _showBookings ? controller.bookedEvents : controller.favoriteEvents;
    final isLoading =
        _showBookings ? controller.isEventsLoading : controller.isFavoritesLoading;
    final errorMsg =
        _showBookings ? controller.eventsError : controller.favoritesError;

    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(title: const Text('Registered & Saved'))
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!widget.showAppBar)
                    Text(
                      _showBookings ? 'Registered Events' : 'Saved Events',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  if (!widget.showAppBar) const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _SegmentButton(
                            label:
                                'Registered (${controller.bookedEvents.length})',
                            selected: _showBookings,
                            activeColor: AppColors.primaryBlue,
                            onTap: () => setState(() => _showBookings = true),
                          ),
                        ),
                        Expanded(
                          child: _SegmentButton(
                            label:
                                'Favorites (${controller.favoriteEvents.length})',
                            selected: !_showBookings,
                            activeColor: AppColors.primaryPink,
                            onTap: () => setState(() => _showBookings = false),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (errorMsg != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.errorLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: AppColors.error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          errorMsg,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _showBookings
                            ? controller.refreshEvents
                            : controller.refreshFavorites,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primaryBlue,
                backgroundColor: AppColors.card,
                onRefresh: () => Future.wait([
                  controller.refreshEvents(),
                  controller.refreshFavorites(),
                ]),
                child: isLoading && items.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryBlue,
                        ),
                      )
                    : items.isEmpty
                        ? ListView(
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(28, 72, 28, 28),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 68,
                                      height: 68,
                                      decoration: BoxDecoration(
                                        color: _showBookings
                                            ? AppColors.lightBlue
                                            : AppColors.lightPink,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _showBookings
                                            ? Icons.confirmation_number_outlined
                                            : Icons.favorite_border_rounded,
                                        size: 32,
                                        color: _showBookings
                                            ? AppColors.primaryBlue
                                            : AppColors.primaryPink,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      _showBookings
                                          ? 'No registered events yet.\nOpen an event and tap "Reserve Spot" to register.'
                                          : 'No favorite events yet.\nTap the heart icon on any event to save it to your account.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, index) {
                              final event = items[index];
                              return EventCard(
                                event: event,
                                isFavorite: controller.isFavorite(event),
                                isBooked: controller.isBooked(event),
                                actionLabel: _showBookings
                                    ? 'Cancel'
                                    : (controller.isBooked(event)
                                        ? 'Reserved ✓'
                                        : (event.isFull
                                            ? 'Full'
                                            : 'View Details')),
                                onActionPressed: _showBookings
                                    ? () => _cancelReservation(event)
                                    : null,
                                onToggleFavorite: () => _toggleFavorite(event),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          EventDetailScreen(eventId: event.id),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
