import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_event.dart';
import '../../models/user_session.dart';
import '../../services/api_client.dart';
import '../../state/controller_scope.dart';

class EventAttendeesSheet extends StatefulWidget {
  const EventAttendeesSheet({super.key, required this.event});

  final AppEvent event;

  @override
  State<EventAttendeesSheet> createState() => _EventAttendeesSheetState();
}

class _EventAttendeesSheetState extends State<EventAttendeesSheet> {
  Future<List<AppUser>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<List<AppUser>> _load() {
    final controller = ControllerScope.of(context);
    final id = widget.event.backendId;
    if (id == null) return Future.value(const []);
    return controller.fetchEventAttendees(id);
  }

  void _retry() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.62,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Participants • ${widget.event.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.event.bookedCount} participants registered of ${widget.event.capacity} spots',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: FutureBuilder<List<AppUser>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryBlue,
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      final err = snapshot.error;
                      final msg =
                          err is ApiException ? err.message : err.toString();
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              msg,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.error),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _retry,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      );
                    }

                    final attendees = snapshot.data ?? const [];
                    if (attendees.isEmpty) {
                      return const Center(
                        child: Text(
                          'No participants registered for this event yet.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: attendees.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final attendee = attendees[index];
                        final initial = attendee.name.isNotEmpty
                            ? attendee.name[0].toUpperCase()
                            : (attendee.email.isNotEmpty
                                ? attendee.email[0].toUpperCase()
                                : 'U');
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: AppColors.lightBlue,
                                child: Text(
                                  initial,
                                  style: const TextStyle(
                                    color: AppColors.primaryBlue,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      attendee.name.isNotEmpty
                                          ? attendee.name
                                          : 'Participant #${attendee.id}',
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      attendee.email,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lightBlue,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  attendee.role.displayLabel,
                                  style: const TextStyle(
                                    color: AppColors.deepBlue,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
