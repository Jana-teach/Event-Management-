import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_event.dart';
import '../../models/event_guest.dart';
import '../../models/user_session.dart';
import '../../services/api_client.dart';
import '../../services/map_launcher.dart';
import '../../state/controller_scope.dart';
import '../../widgets/event_cover_image.dart';
import '../organizer/create_edit_event_screen.dart';
import '../organizer/event_attendees_sheet.dart';
import '../organizer/manage_guests_screen.dart';

class EventDetailScreen extends StatefulWidget {
  const EventDetailScreen({
    super.key,
    required this.eventId,
  });

  final String eventId;

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  bool _expandedDescription = false;
  bool _bookingBusy = false;
  bool _favoriteBusy = false;

  AppEvent? _resolveEvent(BuildContext context) {
    final controller = ControllerScope.of(context);
    for (final e in controller.allEvents) {
      if (e.id == widget.eventId) return e;
    }
    for (final e in controller.visibleHomeEvents) {
      if (e.id == widget.eventId) return e;
    }
    for (final e in controller.favoriteEvents) {
      if (e.id == widget.eventId) return e;
    }
    return null;
  }

  Future<void> _handleUserBookingToggle(AppEvent event) async {
    final controller = ControllerScope.of(context);
    setState(() => _bookingBusy = true);
    try {
      final currentlyBooked = controller.isBooked(event);
      if (currentlyBooked) {
        await controller.cancelBooking(event);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Reservation cancelled.')),
          );
        }
      } else {
        await controller.bookEvent(event);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Spot reserved successfully!')),
          );
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _bookingBusy = false);
    }
  }

  Future<void> _handleFavoriteToggle(AppEvent event) async {
    if (_favoriteBusy) return;
    setState(() => _favoriteBusy = true);
    try {
      await ControllerScope.of(context).toggleFavorite(event);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _favoriteBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ControllerScope.of(context);
    final event = _resolveEvent(context);
    final role = controller.session?.role ?? UserRole.unknown;

    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event Details')),
        body: const Center(
          child: Text(
            'This event is no longer available.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    final isFav = controller.isFavorite(event);
    final isBooked = controller.isBooked(event);
    final canManage = controller.canManageEvent(event);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Stack(
                    children: [
                      EventCoverImage(
                        event: event,
                        height: 255,
                        borderRadius: 24,
                      ),
                      Positioned(
                        left: 14,
                        top: 14,
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.of(context).pop(),
                            child: const Padding(
                              padding: EdgeInsets.all(10),
                              child: Icon(
                                Icons.arrow_back_rounded,
                                color: AppColors.textPrimary,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.title,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 12,
                                runSpacing: 6,
                                children: [
                                  _MetaPill(
                                    icon: Icons.calendar_today_outlined,
                                    label:
                                        '${event.formattedDateShort} • ${event.formattedTime12h}',
                                  ),
                                  _MetaPill(
                                    icon: Icons.location_on_outlined,
                                    label: event.place,
                                  ),
                                  if (event.organizerName != null)
                                    _MetaPill(
                                      icon: Icons.verified_user_outlined,
                                      label: 'Hosted by ${event.organizerName}',
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 106,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlue,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '${event.availableSeats}',
                                style: const TextStyle(
                                  color: AppColors.primaryBlue,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'of ${event.capacity}\nspots left',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.deepBlue,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'About Event',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.lightPink,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                event.category,
                                style: const TextStyle(
                                  color: AppColors.primaryPink,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          event.details,
                          maxLines: _expandedDescription ? null : 3,
                          overflow: _expandedDescription
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                        if (event.details.length > 90)
                          GestureDetector(
                            onTap: () => setState(
                              () =>
                                  _expandedDescription = !_expandedDescription,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _expandedDescription
                                    ? 'show less'
                                    : 'read more...',
                                style: const TextStyle(
                                  color: AppColors.primaryBlue,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.event_seat_outlined,
                                color: AppColors.primaryBlue,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${event.bookedCount} registered • ${event.availableSeats} spots open',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Dedicated Speakers & Guests Section
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Speakers & Guests',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (canManage)
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          ManageGuestsScreen(event: event),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('Manage'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (event.guests.isEmpty)
                          const Text(
                            'No speakers or guests have been announced for this event yet.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          )
                        else
                          for (final guest in event.guests)
                            _GuestCard(guest: guest),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Dedicated Location Section
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Location',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () =>
                              MapLauncher.openEventLocation(context, event),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.lightBlue,
                                  AppColors.lightPink,
                                ],
                              ),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Icon(
                                        Icons.map_outlined,
                                        color: AppColors.primaryBlue,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            event.place,
                                            style: const TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (event.address.trim().isNotEmpty)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 2),
                                              child: Text(
                                                event.address,
                                                style: const TextStyle(
                                                  color:
                                                      AppColors.textSecondary,
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        event.hasCoordinates
                                            ? '${event.latitude!.toStringAsFixed(4)}, ${event.longitude!.toStringAsFixed(4)}'
                                            : 'Venue address lookup',
                                        style: const TextStyle(
                                          color: AppColors.deepBlue,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      onPressed: () =>
                                          MapLauncher.openEventLocation(
                                              context, event),
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.open_in_new_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Open in Maps'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: const BoxDecoration(
                color: AppColors.card,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: canManage
                  ? Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                builder: (_) =>
                                    EventAttendeesSheet(event: event),
                              );
                            },
                            icon: const Icon(Icons.group_outlined),
                            label: const Text('Participants'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      ManageGuestsScreen(event: event),
                                ),
                              );
                            },
                            icon: const Icon(Icons.mic_none_rounded),
                            label: const Text('Guests'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      CreateEditEventScreen(existingEvent: event),
                                ),
                              );
                            },
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit'),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _bookingBusy ||
                                      role != UserRole.user ||
                                      (event.isFull && !isBooked)
                                  ? null
                                  : () => _handleUserBookingToggle(event),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isBooked
                                    ? AppColors.errorLight
                                    : AppColors.primaryBlue,
                                foregroundColor:
                                    isBooked ? AppColors.error : Colors.white,
                                side: isBooked
                                    ? const BorderSide(color: AppColors.error)
                                    : null,
                              ),
                              child: _bookingBusy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                    )
                                  : Text(
                                      role != UserRole.user
                                          ? 'Preview Only'
                                          : isBooked
                                              ? 'Cancel Reservation'
                                              : (event.isFull
                                                  ? 'Event Full'
                                                  : 'Reserve Spot'),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Material(
                          color: isFav
                              ? AppColors.lightPink
                              : AppColors.surfaceSubtle,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: isFav
                                  ? AppColors.primaryPink
                                  : AppColors.border,
                            ),
                          ),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _favoriteBusy
                                ? null
                                : () => _handleFavoriteToggle(event),
                            child: Padding(
                              padding: const EdgeInsets.all(13),
                              child: Icon(
                                isFav
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: isFav
                                    ? AppColors.primaryPink
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestCard extends StatelessWidget {
  const _GuestCard({required this.guest});

  final EventGuest guest;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.lightBlue,
            backgroundImage:
                guest.photoUrl != null ? NetworkImage(guest.photoUrl!) : null,
            child: guest.photoUrl == null
                ? Text(
                    guest.initials,
                    style: const TextStyle(
                      color: AppColors.deepBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  guest.name,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (guest.title.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    guest.title,
                    style: const TextStyle(
                      color: AppColors.primaryBlue,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (guest.bio.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    guest.bio,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.primaryBlue),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
